#!/usr/bin/env python3
"""Nearest local symbol (from dyld_shared_cache_arm64e.symbols) for an unslid address inside an image at IMAGE_BASE.
Usage: dsc-local.py CACHE_DIR IMAGE_BASE_HEX ADDR_HEX [CACHE_BASE_HEX=180000000]"""
import struct, sys, os
d, ib, addr = sys.argv[1], int(sys.argv[2], 16), int(sys.argv[3], 16)
cb = int(sys.argv[4], 16) if len(sys.argv) > 4 else 0x180000000
p = os.path.join(d, 'dyld_shared_cache_arm64e.symbols')
f = open(p, 'rb'); h = f.read(0x200)
lso, lss = struct.unpack_from('<QQ', h, 0x48)
f.seek(lso); info = f.read(24)
nlo, nlc, sto, sts, eno, enc = struct.unpack_from('<IIIIII', info)
f.seek(lso + eno); ents = f.read(enc * 16)
want = ib - cb; hit = None
for i in range(enc):
    off, start, cnt = struct.unpack_from('<QII', ents, i * 16)
    if off == want: hit = (start, cnt); break
if not hit: print('no entry for', hex(want)); sys.exit(1)
start, cnt = hit
f.seek(lso + nlo + start * 16); nl = f.read(cnt * 16)
f.seek(lso + sto); strs = f.read(sts)
best = []
for i in range(cnt):
    sx, ty, sect, desc, val = struct.unpack_from('<IBBHQ', nl, i * 16)
    if sect and val <= addr: best.append((val, strs[sx:strs.index(b'\0', sx)].decode(errors='replace')))
best.sort()
for v, n in best[-4:]: print('%#x +%#x %s' % (v, addr - v, n))
