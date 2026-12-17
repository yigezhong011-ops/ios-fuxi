#!/usr/bin/env python3
"""Read CFString constants (isa, flags, ptr, len) at unslid addresses. Usage: dsc-cfstr.py CACHE_DIR ADDR_HEX..."""
import glob, os, struct, sys
d = sys.argv[1]; maps = []
for p in sorted(glob.glob(os.path.join(d, 'dyld_shared_cache_arm64e*'))):
    if p.endswith(('.symbols', '.map')): continue
    fh = open(p, 'rb'); hh = fh.read(0x200); mo, mc = struct.unpack_from('<II', hh, 0x10); fh.seek(mo); m = fh.read(mc * 32)
    for i in range(mc):
        a, sz, fo = struct.unpack_from('<QQQ', m, i * 32); maps.append((a, sz, fo, fh))
def read(addr, n):
    for a, sz, fo, fh in maps:
        if a <= addr < a + sz: fh.seek(fo + addr - a); return fh.read(n)
for s in sys.argv[2:]:
    a = int(s, 16); b = read(a, 32)
    if not b: print(s, 'unmapped'); continue
    ptr = struct.unpack_from('<Q', b, 16)[0] & 0xfffffffff; ln = struct.unpack_from('<Q', b, 24)[0]
    t = read(ptr, min(ln, 200)) if ptr else None
    print(s, hex(ptr), ln, t)
