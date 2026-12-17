#!/usr/bin/env python3
"""Find local symbols containing TEXT in dyld_shared_cache_arm64e.symbols and optionally disassemble them.
Usage: dsc-sym.py CACHE_DIR TEXT [DIS=0]  (DIS=1 disassembles up to the next symbol, needs capstone)"""
import struct, sys, os, glob
d, text = sys.argv[1], sys.argv[2].encode(); dis = len(sys.argv) > 3 and sys.argv[3] == '1'
f = open(os.path.join(d, 'dyld_shared_cache_arm64e.symbols'), 'rb'); h = f.read(0x200)
lso, lss = struct.unpack_from('<QQ', h, 0x48)
f.seek(lso); nlo, nlc, sto, sts, eno, enc = struct.unpack_from('<IIIIII', f.read(24))
f.seek(lso + nlo); nl = f.read(nlc * 16); f.seek(lso + sto); strs = f.read(sts)
vals = sorted(set(struct.unpack_from('<IBBHQ', nl, i * 16)[4] for i in range(nlc) if nl[i * 16 + 5]))
import bisect
def read(addr, n):
    for p in sorted(glob.glob(os.path.join(d, 'dyld_shared_cache_arm64e*'))):
        if p.endswith(('.symbols', '.map')): continue
        with open(p, 'rb') as fh:
            hh = fh.read(0x200); mo, mc = struct.unpack_from('<II', hh, 0x10); fh.seek(mo); m = fh.read(mc * 32)
            for i in range(mc):
                a, sz, fo = struct.unpack_from('<QQQ', m, i * 32)
                if a <= addr < a + sz: fh.seek(fo + addr - a); return fh.read(n)
for i in range(nlc):
    sx, ty, sect, desc, val = struct.unpack_from('<IBBHQ', nl, i * 16)
    name = strs[sx:strs.index(b'\0', sx)]
    if text in name and sect:
        j = bisect.bisect_right(vals, val); end = vals[j] if j < len(vals) else val + 0x200
        print('%#x %#x %s' % (val, end - val, name.decode(errors='replace')))
        if dis:
            import subprocess, glob as g
            b = read(val, min(end - val, 0x1000))
            out = subprocess.run(['/usr/bin/llvm-mc', '--disassemble', '-triple=arm64e-apple-ios'],
                                 input=' '.join('0x%02x' % x for x in b), capture_output=True, text=True).stdout
            lines = [l.strip() for l in out.splitlines() if l.strip() and not l.strip().startswith('.')]
            for k, l in enumerate(lines): print('  %x: %s' % (val + 4 * k, l))
