#!/usr/bin/env python3
"""Name the function around an unslid address in one dyld shared cache image (lief). Usage: dsc-func.py CACHE_DIR IMAGE_SUBSTR ADDR_HEX"""
import sys, lief
d, sub, addr = sys.argv[1], sys.argv[2], int(sys.argv[3], 16)
c = lief.dsc.load(d)
lib = next(l for l in c.libraries if sub in l.path)
print(lib.path, hex(lib.address))
m = lib.get()
best = []
for s in m.symbols:
    v = s.value
    if v and v <= addr: best.append((v, s.name))
best.sort(); print('symbols:', [(hex(v), n, hex(addr - v)) for v, n in best[-3:]])
try:
    meta = m.objc_metadata
    cands = []
    for cls in meta.classes:
        for meth in cls.methods:
            if meth.address and meth.address <= addr: cands.append((meth.address, '%s %s' % (cls.name, meth.name)))
    cands.sort(); print('objc:', [(hex(v), n, hex(addr - v)) for v, n in cands[-3:]])
except Exception as e:
    print('objc failed', e)
