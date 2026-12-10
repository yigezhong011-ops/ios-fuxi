#!/usr/bin/env python3
# Local read-only probe, round 40 (Claude 2026-12-10): resolve the MobileGestalt key CFStrings read by the HardwareModel block
# (0x1a7c87834) and GestaltIos::getHardwareModelName (0x1a7c918d0). Text only.
import re, subprocess, os, struct
DSC = os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e')
def run(*a): return subprocess.run(['ipsw', 'dsc', *a], capture_output=True, text=True).stdout
def dump(addr, size):
    b = bytearray()
    for l in run('dump', DSC, hex(addr), '--size', hex(size)).splitlines():
        m = re.match(r'^[0-9a-f]+:\s+((?:[0-9a-f]{2}\s+)+)', l)
        if m: b += bytes(int(x, 16) for x in m.group(1).split())
    return bytes(b[:size])
def cfstr(slot):
    rawp = struct.unpack('<Q', dump(slot, 8))[0]
    p = rawp & 0x7ffffffff
    if p < 0x180000000: p += 0x180000000   # DSC slide-info v5 stores offsets from the cache base
    print(f'   slot raw {rawp:#x} -> {p:#x}')
    raw = dump(p, 32)
    if len(raw) < 32: return f'? cannot read {p:#x}'
    sp = struct.unpack('<Q', raw[16:24])[0] & 0x7ffffffff
    if sp < 0x180000000: sp += 0x180000000
    ln = struct.unpack('<Q', raw[24:32])[0]
    return dump(sp, min(ln, 80)).decode('utf-8', 'replace') if 0 < ln < 200 else f'? ptr {p:#x} str {sp:#x} len {ln}'
for start, count in ((0x1a7c87834, 140), (0x1a7c918d0, 70)):
    out = run('disass', DSC, '--vaddr', hex(start), '--count', str(count))
    regs = {}
    print(f'##### {start:#x}')
    for l in out.splitlines():
        m = re.search(r'adrp\s+(x\d+), (0x[0-9a-f]+)', l)
        if m: regs[m.group(1)] = int(m.group(2), 16)
        m = re.search(r'(0x[0-9a-f]+):.*add\s+(x\d+), (x\d+), #(0x[0-9a-f]+) ; _ptr.__NSCFConstantString', l)
        if m and m.group(3) in regs:
            slot = regs[m.group(3)] + int(m.group(4), 16)
            print(f'{m.group(1)} slot {slot:#x}: {cfstr(slot)!r}')
