#!/usr/bin/env python3
"""Find which dyld shared cache image contains an unslid address, and the nearest symbol before it.
Usage: dsc-addr.py CACHE_DIR ADDR_HEX"""
import os, struct, sys, glob
d, addr = sys.argv[1], int(sys.argv[2], 16)
main = os.path.join(d, 'dyld_shared_cache_arm64e')
files = [main] + sorted(f for f in glob.glob(main + '.*') if not f.endswith('.symbols'))
def maps(path):
    b = open(path, 'rb').read(0x200)
    mo, mc = struct.unpack_from('<II', b, 0x10)
    with open(path, 'rb') as f:
        f.seek(mo); m = f.read(mc * 32)
    return [struct.unpack_from('<QQQII', m, i * 32) for i in range(mc)]  # addr size fileoff maxprot initprot
def read_va(va, n):
    for p in files:
        for a, s, fo, _, _ in maps(p):
            if a <= va < a + s:
                with open(p, 'rb') as f:
                    f.seek(fo + va - a); return f.read(n)
    return None
h = open(main, 'rb').read(0x200)
io, ic = struct.unpack_from('<II', h, 0x1c0)
with open(main, 'rb') as f:
    f.seek(io); raw = f.read(ic * 32)
imgs = []
for i in range(ic):
    a, _, _, po, _ = struct.unpack_from('<QQQII', raw, i * 32)
    with open(main, 'rb') as f:
        f.seek(po); name = f.read(512).split(b'\0')[0].decode()
    imgs.append((a, name))
imgs.sort()
best = max((x for x in imgs if x[0] <= addr), key=lambda x: x[0])
print('image', best[1], 'base %#x off %#x' % (best[0], addr - best[0]))
# Symbols: LC_SYMTAB of the image (exported + non-local symbols)
base = best[0]; hdr = read_va(base, 0x8000)
ncmds, sizeofcmds = struct.unpack_from('<II', hdr, 16)
off = 32; segs = {}; symtab = None
for _ in range(ncmds):
    cmd, sz = struct.unpack_from('<II', hdr, off)
    if cmd == 0x19:
        name = hdr[off + 8:off + 24].split(b'\0')[0].decode()
        vm, vs, fo, fs = struct.unpack_from('<QQQQ', hdr, off + 24); segs[name] = (vm, vs, fo, fs)
    if cmd == 0x2:
        symtab = struct.unpack_from('<IIII', hdr, off + 8)
    off += sz
if symtab and '__LINKEDIT' in segs:
    so, ns, stro, strs = symtab; le_vm, _, le_fo, _ = segs['__LINKEDIT']
    print('symtab', [hex(x) for x in symtab], 'linkedit', [hex(x) for x in segs['__LINKEDIT']], 'files', [os.path.basename(f) for f in files][-3:])
    for p in files:
        for a, s, fo, _, _ in maps(p):
            if fo <= so < fo + s and a <= le_vm < a + s: print('  linkedit map in', os.path.basename(p), hex(a), hex(fo))
    syms = read_va(le_vm + so - le_fo, ns * 16); strt = read_va(le_vm + stro - le_fo, strs)
    cand = []
    for i in range(ns):
        sx, ty, sect, desc, val = struct.unpack_from('<IBBHQ', syms, i * 16)
        if sect and val <= addr: cand.append((val, strt[sx:strt.index(b'\0', sx)].decode(errors='replace')))
    cand.sort()
    for v, n in cand[-3:]: print('sym %#x +%#x %s' % (v, addr - v, n))
else:
    print('no symtab', symtab, list(segs))
