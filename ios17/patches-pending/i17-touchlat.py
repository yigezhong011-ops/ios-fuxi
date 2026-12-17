#!/usr/bin/env python3
"""i17-touchlat.py ROOT... (研究会话 2026-12-17):
Touch-to-latch input latency measurement for iOS 17 (zero hot-path overhead, zero __DATA bloat).

Records when each touch report enters the kernel HID pipeline (FuxiTouchProbe.cpp: both hardware
FTM5 publish() and USB INPUT publishSynthetic()) into a 32 KiB heap-allocated ring buffer using
the exact same mach_absolute_time() -> us clock as NativeLegacyDisplay::native_legacy_ring.

In FuxiCpuFreqLog.cpp (background logThread, off the display/touch critical path), correlates each
touch event against the FIRST newly submitted swap (ev == 1, valUs >= touchUs) that subsequently
latches on DPU (ev == 5, latchUs >= valUs), split into:
  - down: press-to-first-frame (按下到首帧)
  - drag: per-move latency while finger is moving (拖动中每帧; stationary hold repeats ignored)

Prints at most one summary line per log window that had touch activity (silent when idle), with
both current-window and cumulative median / p95 / max (0.1 ms precision) plus mean val/latch split.
Compatible with i17-seq.py in either order.
"""
import sys
from pathlib import Path

# --- Patch 1: FuxiTouchProbe.cpp ---
TP_DECL_ANCHOR = 'volatile uint32_t native_touch_irq_stats[4];\n'
TP_DECL_ADD = (
    '// fuxi touch-to-latch latency ring (heap-allocated in touchThread so __DATA stays small):\n'
    '// [0] = nowUs() (mach_absolute_time -> us, same clock as native_legacy_ring), [1] = kind (1 down, 2 move, 0 up).\n'
    'volatile uint64_t (*native_touch_lat_ring)[2];\n'
    'volatile uint32_t native_touch_lat_cap;\n'
    'volatile uint32_t native_touch_lat_count;\n'
)

TP_HELPER_ANCHOR = 'static uint64_t nowMs(void) {uint64_t a = mach_absolute_time(), ns = 0; absolutetime_to_nanoseconds(a, &ns); return ns / 1000000;}\n'
TP_HELPER_ADD = (
    'static uint64_t nowUs(void) {uint64_t a = mach_absolute_time(), ns = 0; absolutetime_to_nanoseconds(a, &ns); return ns / 1000;}\n'
    'static volatile uint32_t gTouchLatLock;\n'
    'static bool gTouchLatDown;\n'
    'static int gTouchLatPrevX, gTouchLatPrevY;\n'
    'static void recordTouchLat(unsigned count, int x, int y) {\n'
    '    while (__atomic_exchange_n(&gTouchLatLock, 1u, __ATOMIC_ACQUIRE)) {}\n'
    '    uint64_t kind = 99;\n'
    '    if (count > 0) {\n'
    '        if (!gTouchLatDown) {\n'
    '            gTouchLatDown = true; gTouchLatPrevX = x; gTouchLatPrevY = y; kind = 1;\n'
    '        } else if (x != gTouchLatPrevX || y != gTouchLatPrevY) {\n'
    '            gTouchLatPrevX = x; gTouchLatPrevY = y; kind = 2;\n'
    '        }\n'
    '    } else if (gTouchLatDown) {\n'
    '        gTouchLatDown = false; kind = 0;\n'
    '    }\n'
    '    if (kind <= 2 && native_touch_lat_ring && native_touch_lat_cap) {\n'
    '        const uint32_t n = native_touch_lat_count;\n'
    '        volatile uint64_t *slot = native_touch_lat_ring[n & (native_touch_lat_cap - 1)];\n'
    '        slot[0] = nowUs();\n'
    '        slot[1] = kind;\n'
    '        __atomic_store_n(&native_touch_lat_count, n + 1, __ATOMIC_RELEASE);\n'
    '    }\n'
    '    __atomic_store_n(&gTouchLatLock, 0u, __ATOMIC_RELEASE);\n'
    '}\n'
)

TP_PUB1_ANCHOR = (
    '    native_touch_seq = native_touch_seq + 1;\n'
    '    if (void (*sink)(void *) = __atomic_load_n(&gTouchSink, __ATOMIC_ACQUIRE)) sink(gTouchSinkContext);\n'
    '}\n'
    '\n'
    '// Synthetic contact'
)
TP_PUB1_NEW = (
    '    native_touch_seq = native_touch_seq + 1;\n'
    '    recordTouchLat(count, count ? native_touch_xs[0] : 0, count ? native_touch_ys[0] : 0);\n'
    '    if (void (*sink)(void *) = __atomic_load_n(&gTouchSink, __ATOMIC_ACQUIRE)) sink(gTouchSinkContext);\n'
    '}\n'
    '\n'
    '// Synthetic contact'
)

TP_PUB2_ANCHOR = (
    '    if (count) {native_touch_xs[0] = x; native_touch_ys[0] = y; native_touch_ids[0] = 9;}\n'
    '    __asm__ volatile("dmb ish" ::: "memory");\n'
    '    native_touch_seq = native_touch_seq + 1;\n'
    '    if (void (*sink)(void *) = __atomic_load_n(&gTouchSink, __ATOMIC_ACQUIRE)) sink(gTouchSinkContext);\n'
)
TP_PUB2_NEW = (
    '    if (count) {native_touch_xs[0] = x; native_touch_ys[0] = y; native_touch_ids[0] = 9;}\n'
    '    __asm__ volatile("dmb ish" ::: "memory");\n'
    '    native_touch_seq = native_touch_seq + 1;\n'
    '    recordTouchLat(count, x, y);\n'
    '    if (void (*sink)(void *) = __atomic_load_n(&gTouchSink, __ATOMIC_ACQUIRE)) sink(gTouchSinkContext);\n'
)

TP_ALLOC_ANCHOR = '    bzero(static_cast<void *>(s), sizeof *s);   // IOMallocType runs no constructor: every field starts at zero\n'
TP_ALLOC_NEW = TP_ALLOC_ANCHOR + (
    '    if (!native_touch_lat_ring) {\n'
    '        constexpr uint32_t kTouchLatCap = 2048;\n'
    '        auto *r = static_cast<volatile uint64_t (*)[2]>(IOMallocZeroData(sizeof(uint64_t) * 2 * kTouchLatCap));\n'
    '        if (r) {native_touch_lat_ring = r; __asm__ volatile("dmb ish" ::: "memory"); native_touch_lat_cap = kTouchLatCap;}\n'
    '    }\n'
)

# --- Patch 2: FuxiCpuFreqLog.cpp ---
FL_INC_ANCHOR = '#include <kern/thread.h>\n'
FL_INC_NEW = '#include <kern/thread.h>\n#include <kern/clock.h>\n'
FL_DECL_ANCHOR = 'extern volatile uint32_t native_legacy_ring_count __attribute__((weak_import));\n'
FL_DECL_NEW = FL_DECL_ANCHOR + (
    'extern volatile uint64_t (*native_touch_lat_ring)[2] __attribute__((weak_import));\n'
    'extern volatile uint32_t native_touch_lat_cap __attribute__((weak_import));\n'
    'extern volatile uint32_t native_touch_lat_count __attribute__((weak_import));\n'
)

FL_FUNC_ANCHOR = '// TASK_POWER_INFO (flavor 21):'
FL_FUNC_NEW = r'''// Touch-to-latch latency correlation (off critical path, heap-allocated so __DATA stays small).
// Matches each touch down (kind 1) or drag move (kind 2) to the FIRST newly submitted swap (ev==1, valUs>=touchUs)
// that latches on DPU (ev==5, latchUs>=valUs). Reports median / p95 / max (0.1 ms resolution) for window and session.
struct TouchLatHist {
    uint32_t bins[5001];   // 0.0 .. 500.0 ms in 0.1 ms steps
    uint32_t n;
    uint32_t maxTenth;
    uint64_t valSumUs;
    uint64_t pipeSumUs;
};
struct TouchDoneFrame { uint64_t valUs, latchUs; };
struct TouchLatState {
    static constexpr uint32_t kFrameCap = 4096;
    uint32_t frameSeen, touchSeen;
    uint64_t tagValUs[64];
    uint32_t tagId[64];
    TouchDoneFrame done[kFrameCap];
    uint32_t doneHead, doneTail;
    TouchLatHist winDown, winDrag, allDown, allDrag;
    uint32_t winMiss, allMiss;
};
TouchLatState *gTouchLat;

void touchHistAdd(TouchLatHist &h, uint64_t latUs, uint64_t valUs, uint64_t pipeUs) {
    uint32_t t = uint32_t((latUs + 50) / 100);
    if (t > 5000) t = 5000;
    h.bins[t]++;
    h.n++;
    if (t > h.maxTenth) h.maxTenth = t;
    h.valSumUs += valUs;
    h.pipeSumUs += pipeUs;
}

uint32_t touchHistPct(const TouchLatHist &h, unsigned num, unsigned den) {
    if (!h.n) return 0;
    const uint32_t target = (h.n * num + den - 1) / den;
    uint32_t acc = 0;
    for (uint32_t b = 0; b <= 5000; ++b) {
        acc += h.bins[b];
        if (acc >= target) return b;
    }
    return 5000;
}

uint64_t touchNowUs() {
    uint64_t ns = 0;
    absolutetime_to_nanoseconds(mach_absolute_time(), &ns);
    return ns / 1000;
}

void touchLatRow() {
    if (!&native_legacy_ring || !native_legacy_ring || !native_legacy_ring_cap) return;
    if (!&native_touch_lat_ring || !native_touch_lat_ring || !native_touch_lat_cap) return;
    if (!gTouchLat) {
        gTouchLat = static_cast<TouchLatState *>(IOMallocZeroData(sizeof(TouchLatState)));
        if (!gTouchLat) return;
    }
    TouchLatState &st = *gTouchLat;

    // 1. Drain newly latched frames (ev==1 validated -> ev==5 latched) from native_legacy_ring.
    const uint32_t fcap = native_legacy_ring_cap, fend = native_legacy_ring_count;
    uint32_t ffrom = st.frameSeen;
    if (fend - ffrom > fcap) ffrom = fend - fcap;
    st.frameSeen = fend;
    for (uint32_t i = ffrom; i != fend; ++i) {
        const volatile uint64_t *e = native_legacy_ring[i & (fcap - 1)];
        const uint64_t us = e[0], word = e[1];
        const unsigned ev = unsigned(word >> 56);
        const uint32_t tag = uint32_t(word & 0xffffff);
        if (ev == 1) {
            st.tagValUs[tag & 63] = us;
            st.tagId[tag & 63] = tag;
        } else if (ev == 5 && st.tagId[tag & 63] == tag && st.tagValUs[tag & 63] && us >= st.tagValUs[tag & 63]) {
            if (st.doneTail - st.doneHead >= TouchLatState::kFrameCap) st.doneHead++;
            st.done[st.doneTail & (TouchLatState::kFrameCap - 1)] = {st.tagValUs[tag & 63], us};
            st.doneTail++;
            st.tagValUs[tag & 63] = 0;
        }
    }

    // 2. Match pending touch events against first frame with valUs >= touchUs (within 500 ms).
    const uint32_t tcap = native_touch_lat_cap;
    const uint32_t tend = __atomic_load_n(&native_touch_lat_count, __ATOMIC_ACQUIRE);
    uint32_t tfrom = st.touchSeen;
    if (tend - tfrom > tcap) tfrom = tend - tcap;
    const uint64_t now = touchNowUs();
    for (uint32_t i = tfrom; i != tend; ++i) {
        const volatile uint64_t *te = native_touch_lat_ring[i & (tcap - 1)];
        const uint64_t tUs = te[0];
        const uint64_t kind = te[1];
        if (kind == 0) {st.touchSeen = i + 1; continue;}
        while (st.doneHead != st.doneTail && st.done[st.doneHead & (TouchLatState::kFrameCap - 1)].valUs < tUs) {
            st.doneHead++;
        }
        if (st.doneHead != st.doneTail) {
            const TouchDoneFrame &df = st.done[st.doneHead & (TouchLatState::kFrameCap - 1)];
            const uint64_t latUs = df.latchUs >= tUs ? (df.latchUs - tUs) : 0;
            if (latUs <= 500000) {
                const uint64_t vUs = df.valUs - tUs;
                const uint64_t pUs = df.latchUs >= df.valUs ? (df.latchUs - df.valUs) : 0;
                if (kind == 1) {
                    touchHistAdd(st.winDown, latUs, vUs, pUs);
                    touchHistAdd(st.allDown, latUs, vUs, pUs);
                } else if (kind == 2) {
                    touchHistAdd(st.winDrag, latUs, vUs, pUs);
                    touchHistAdd(st.allDrag, latUs, vUs, pUs);
                }
            } else {
                st.winMiss++; st.allMiss++;
            }
            st.touchSeen = i + 1;
        } else {
            if (now >= tUs && now - tUs < 500000) break;   // frame may still be in flight; keep for next window
            st.winMiss++; st.allMiss++;
            st.touchSeen = i + 1;
        }
    }

    if (!st.winDown.n && !st.winDrag.n) return;
    const uint32_t wd50 = touchHistPct(st.winDown, 50, 100), wd95 = touchHistPct(st.winDown, 95, 100), wdm = st.winDown.maxTenth;
    const uint32_t wg50 = touchHistPct(st.winDrag, 50, 100), wg95 = touchHistPct(st.winDrag, 95, 100), wgm = st.winDrag.maxTenth;
    const uint32_t ad50 = touchHistPct(st.allDown, 50, 100), ad95 = touchHistPct(st.allDown, 95, 100);
    const uint32_t ag50 = touchHistPct(st.allDrag, 50, 100), ag95 = touchHistPct(st.allDrag, 95, 100);
    const uint32_t adv = st.allDown.n ? uint32_t((st.allDown.valSumUs / st.allDown.n + 50) / 100) : 0;
    const uint32_t adp = st.allDown.n ? uint32_t((st.allDown.pipeSumUs / st.allDown.n + 50) / 100) : 0;
    const uint32_t agv = st.allDrag.n ? uint32_t((st.allDrag.valSumUs / st.allDrag.n + 50) / 100) : 0;
    const uint32_t agp = st.allDrag.n ? uint32_t((st.allDrag.pipeSumUs / st.allDrag.n + 50) / 100) : 0;
    IOLog("fuxi touch-lat: win down n=%u med=%u.%u p95=%u.%u max=%u.%u | drag n=%u med=%u.%u p95=%u.%u max=%u.%u (miss=%u) | "
          "all down n=%u med=%u.%u p95=%u.%u(v=%u.%u l=%u.%u) | drag n=%u med=%u.%u p95=%u.%u(v=%u.%u l=%u.%u) ms\n",
          st.winDown.n, wd50 / 10, wd50 % 10, wd95 / 10, wd95 % 10, wdm / 10, wdm % 10,
          st.winDrag.n, wg50 / 10, wg50 % 10, wg95 / 10, wg95 % 10, wgm / 10, wgm % 10, st.winMiss,
          st.allDown.n, ad50 / 10, ad50 % 10, ad95 / 10, ad95 % 10, adv / 10, adv % 10, adp / 10, adp % 10,
          st.allDrag.n, ag50 / 10, ag50 % 10, ag95 / 10, ag95 % 10, agv / 10, agv % 10, agp / 10, agp % 10);
    memset(&st.winDown, 0, sizeof st.winDown);
    memset(&st.winDrag, 0, sizeof st.winDrag);
    st.winMiss = 0;
}

''' + FL_FUNC_ANCHOR

FL_CALL_ANCHOR = 'frameRow(); cpuRow();'
FL_CALL_NEW = 'frameRow(); touchLatRow(); cpuRow();'


def patch_file(p: Path, marker: str, reps):
    s = p.read_text()
    if marker in s:
        return False
    for old, new in reps:
        c = s.count(old)
        assert c == 1, f"{p}: anchor count={c} for {old[:60]!r}"
        s = s.replace(old, new)
    p.write_text(s)
    return True


def main():
    assert len(sys.argv) >= 2, "usage: i17-touchlat.py ROOT..."
    found_tp = found_fl = 0
    for r in sys.argv[1:]:
        for p in sorted(Path(r).rglob('FuxiTouchProbe.cpp')):
            found_tp += 1
            if patch_file(p, 'native_touch_lat_ring', [
                (TP_DECL_ANCHOR, TP_DECL_ANCHOR + TP_DECL_ADD),
                (TP_HELPER_ANCHOR, TP_HELPER_ANCHOR + TP_HELPER_ADD),
                (TP_PUB1_ANCHOR, TP_PUB1_NEW),
                (TP_PUB2_ANCHOR, TP_PUB2_NEW),
                (TP_ALLOC_ANCHOR, TP_ALLOC_NEW),
            ]):
                print('i17-touchlat (touch):', p)
        for p in sorted(Path(r).rglob('FuxiCpuFreqLog.cpp')):
            found_fl += 1
            if patch_file(p, 'fuxi touch-lat:', [
                (FL_INC_ANCHOR, FL_INC_NEW),
                (FL_DECL_ANCHOR, FL_DECL_NEW),
                (FL_FUNC_ANCHOR, FL_FUNC_NEW),
                (FL_CALL_ANCHOR, FL_CALL_NEW),
            ]):
                print('i17-touchlat (log):', p)
    assert found_tp and found_fl, f"expected both FuxiTouchProbe.cpp ({found_tp}) and FuxiCpuFreqLog.cpp ({found_fl})"


if __name__ == '__main__':
    main()
