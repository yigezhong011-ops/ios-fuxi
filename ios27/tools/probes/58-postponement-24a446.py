#!/usr/bin/env python3
"""
Read-only probe (Task 3, Antigravity 2026-12-11):
Locate the two Internet PDP postponement guard offsets in iOS 27 (24A446) CommCenter
using the 20-byte cross-version signature from hakios-m0_commcenter_re.md (Q2).

Exact 23G90 20-byte signature:
  10 09 3f d7   blraa x8, x16
  80 00 00 34   cbz   w0, +0x10
  28 00 80 12   mov   w8, #-2
  68 02 00 b9   str   w8, [x19]
  20 00 80 52   mov   w0, #1

Fallback (if registers or branch target shifted slightly in 24A446):
  scans for `mov wN, #-2` (0x12800020 mask 0xffffffe0) followed within 16 bytes
  by `mov w0, #1` (0x52800020) and preceded within 16 bytes by `cbz w0, ...` + `blraa`.

Text-only output, zero binary copies.
"""
import glob
import os
import struct
import sys

EXACT_20 = bytes.fromhex("10093fd78000003428008012680200b920008052")


def find_commcenter():
    if len(sys.argv) > 1 and os.path.isfile(sys.argv[1]):
        return sys.argv[1]
    candidates = [
        os.path.expanduser("~/ci/rootfs/System/Library/Frameworks/CoreTelephony.framework/Support/CommCenter"),
        os.path.expanduser("~/ci/work/rootfs/System/Library/Frameworks/CoreTelephony.framework/Support/CommCenter"),
        os.path.expanduser("~/ci/commcenter/CommCenter"),
    ]
    for c in candidates:
        if os.path.isfile(c):
            return c
    for pat in [
        os.path.expanduser("~/ci/**/CommCenter"),
        "/tmp/**/CommCenter",
    ]:
        for hit in glob.glob(pat, recursive=True):
            if os.path.isfile(hit) and os.path.getsize(hit) > 5 * 1024 * 1024:
                return hit
    return None


def main():
    path = find_commcenter()
    if not path:
        print("CommCenter binary not found automatically; pass path as argv[1].")
        sys.exit(2)

    data = open(path, "rb").read()
    print(f"Target: {path} ({len(data)} bytes)")

    # 1. Exact 20-byte signature search (23G90 hakios Q2)
    hits = []
    pos = 0
    while True:
        idx = data.find(EXACT_20, pos)
        if idx < 0:
            break
        hits.append(idx)
        pos = idx + 4

    print(f"\n[Exact 20-byte hits]: {len(hits)}")
    for idx in hits:
        patch_off = idx + 4  # cbz w0, +0x10
        ctx = data[max(0, idx - 32): idx + 28]
        print(f"  sig_off={idx:#x}  patch_off(cbz)={patch_off:#x}  orig={data[patch_off:patch_off+4].hex()}  repl=04000014")
        words = [struct.unpack_from("<I", ctx, o)[0] for o in range(0, len(ctx) - (len(ctx) % 4), 4)]
        base = max(0, idx - 32)
        print("  ctx:", " ".join(f"{base + i*4:#x}:{w:08x}" for i, w in enumerate(words)))

    # 2. Relaxed search if exact hit count != 2
    if len(hits) != 2:
        print("\n[Relaxed search: blraa ... cbz w0 ... mov wN,#-2 ... str wN,[xM] ... mov w0,#1]")
        relaxed = []
        n = len(data) - 20
        for off in range(0, n, 4):
            w2 = struct.unpack_from("<I", data, off + 8)[0]
            if (w2 & 0xFFFFFFE0) != 0x12800020:  # mov wN, #-2 (movn wN, #1)
                continue
            w4 = struct.unpack_from("<I", data, off + 16)[0]
            if w4 != 0x52800020:  # mov w0, #1
                continue
            w1 = struct.unpack_from("<I", data, off + 4)[0]
            if (w1 & 0xFF00001F) != 0x34000000:  # cbz w0, ...
                continue
            w0 = struct.unpack_from("<I", data, off)[0]
            if (w0 & 0xFFFFFC00) != 0xD73F0800:  # blraa xA, xB
                continue
            relaxed.append(off)
        print(f"  relaxed hits: {len(relaxed)}")
        for off in relaxed[:20]:
            w = struct.unpack_from("<5I", data, off)
            print(f"  sig_off={off:#x}  patch_off(cbz)={off+4:#x}  insns=" + " ".join(f"{x:08x}" for x in w))


if __name__ == "__main__":
    main()
