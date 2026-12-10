#!/usr/bin/env python3
# Local read-only probe, round 38 (Claude 2026-12-10): rebuild the hardware-model table __TelephonyRadiosDetermineRadio builds
# on its stack. Each entry: 8 const bytes (ldr d0 from __const) then a 2-3 char prefix copied over bytes 5..7, then a u32 (w19/...).
# Prints index, the const bytes, the prefix string and the trailing u32. Also prints the tail of the function (how the match
# result becomes the product). Text only.
import re, subprocess, os
DSC = os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e')
lines = open('/tmp/det.txt').read().splitlines()
def dump(addr, size):
    out = subprocess.run(['ipsw', 'dsc', 'dump', DSC, hex(addr), '--size', hex(size)], capture_output=True, text=True).stdout
    b = bytearray()
    for l in out.splitlines():
        m = re.match(r'^[0-9a-f]+:\s+((?:[0-9a-f]{2}\s+)+)', l)
        if m: b += bytes(int(x, 16) for x in m.group(1).split())
    return bytes(b[:size])
regs = {}          # x-reg -> address from adrp/add
wval = {}          # w-reg -> immediate
pending_d0 = None
entries = []
cur = {}
for l in lines:
    m = re.search(r'adrp\s+(x\d+), (0x[0-9a-f]+)', l)
    if m: regs[m.group(1)] = int(m.group(2), 16); continue
    m = re.search(r'add\s+(x\d+), (x\d+), #(0x[0-9a-f]+|\d+)', l)
    if m and m.group(2) in regs: regs[m.group(1)] = regs[m.group(2)] + int(m.group(3), 0); continue
    m = re.search(r'mov\s+(x\d+), (x\d+)$', l.split(';')[0].strip())
    if m and m.group(2) in regs: regs[m.group(1)] = regs[m.group(2)]; continue
    m = re.search(r'mov\s+(w\d+), #(0x[0-9a-f]+|\d+)', l)
    if m: wval[m.group(1)] = int(m.group(2), 0)
    m = re.search(r'ldr\s+d0, \[(x\d+), #(0x[0-9a-f]+)\]', l)
    if m and m.group(1) in regs: cur = {'const': regs[m.group(1)] + int(m.group(2), 16)}; continue
    m = re.search(r'stur\s+(w\d+), \[fp, #-0x70\]', l)
    if m and cur is not None: cur['tail'] = wval.get(m.group(1)); continue
    if 'strlcpy' in l and cur:
        cur['str'] = regs.get('x1'); entries.append(cur); cur = {}
print('entries', len(entries))
for i, e in enumerate(entries):
    c = dump(e['const'], 8) if e.get('const') else b''
    s = dump(e['str'], 4).split(b'\0')[0].decode('ascii', 'replace') if e.get('str') else '?'
    print(f"{i:3d} prod {i + 0x21:#05x} const {c.hex()} prefix {s!r} tail {e.get('tail')}")
print('##### tail of the function')
for l in lines[-140:]:
    print(l[:150])
