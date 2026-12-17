#!/usr/bin/env python3
"""dsc-exp-dis.py IMAGE_SUBSTR SYMTEXT [NINSN] : find symbols (exported or local) containing SYMTEXT in one dyld cache image
(lief) and disassemble each with llvm-mc. Also prints called stub targets' names where lief knows them."""
import sys, subprocess, lief, struct, glob, os
D = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
sub, text = sys.argv[1], sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 80
c = lief.dsc.load(D)
lib = next(l for l in c.libraries if l.path.endswith(sub) or ('/' + sub + '.framework/') in l.path)
print(lib.path, hex(lib.address))
m = lib.get()
def read(addr, size):
    for p in sorted(glob.glob(os.path.join(D, 'dyld_shared_cache_arm64e*'))):
        if p.endswith(('.symbols', '.map', '.atlas')): continue
        with open(p, 'rb') as fh:
            hh = fh.read(0x200); mo, mc = struct.unpack_from('<II', hh, 0x10); fh.seek(mo); mm = fh.read(mc * 32)
            for i in range(mc):
                a, sz, fo = struct.unpack_from('<QQQ', mm, i * 32)
                if a <= addr < a + sz: fh.seek(fo + addr - a); return fh.read(size)
seen = set()
for s in m.symbols:
    if text in s.name and s.value and s.value not in seen:
        seen.add(s.value)
        print('== %s %#x' % (s.name, s.value))
        b = read(s.value, 4 * n)
        out = subprocess.run(['/usr/bin/llvm-mc', '--disassemble', '-triple=arm64e-apple-ios'],
                             input=' '.join('0x%02x' % x for x in b), capture_output=True, text=True).stdout
        for k, l in enumerate([l.strip() for l in out.splitlines() if l.strip() and not l.strip().startswith('.')]):
            print('  %x: %s' % (s.value + 4 * k, l))
            if l.startswith('ret') and k > 3: break
