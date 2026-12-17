#!/usr/bin/env python3
"""dsc-cls.py VMADDR_HEX... : name of the ObjC class object at each address in the dyld shared cache (and its superclass chain)."""
import os, struct, sys
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
maps = []
for f in sorted(os.listdir(C)):
    if not f.startswith('dyld_shared_cache_arm64e') or f.endswith('.symbols') or f.endswith('.map'): continue
    p = os.path.join(C, f)
    with open(p, 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10); fh.seek(mo); raw = fh.read(mc * 32)
    for i in range(mc):
        addr, size, fo, mx, ip = struct.unpack_from('<QQQII', raw, i * 32)
        maps.append((addr, size, fo, p))
fhs = {}
def rd(va, n):
    for addr, size, fo, p in maps:
        if addr <= va < addr + size:
            fh = fhs.setdefault(p, open(p, 'rb')); fh.seek(fo + va - addr); return fh.read(n)
    return None
def ptr(v):  # slide info v5: low 34 bits = offset from the cache base 0x180000000
    if not v: return 0
    t = v & 0xfffffffff
    if 0x180000000 <= t < 0x300000000: return t   # plain (rebased) pointer
    return 0x180000000 + (v & 0xffffffff)   # authenticated: offset from the cache base, high bits = PAC diversity
def cstr(va):
    b = rd(va, 128); return b.split(b'\0')[0].decode(errors='replace') if b else '?'
def name(cls, dbg):
    d = rd(cls, 40)
    if not d: return None, None
    raw = struct.unpack_from('<5Q', d)
    if dbg: print('  raw', [hex(x) for x in raw])
    sup = ptr(raw[1]); data = ptr(raw[4]) & ~7
    ro = rd(data, 32)
    if not ro: return None, sup
    if dbg: print('  data', hex(data), 'ro', [hex(x) for x in struct.unpack_from('<4Q', ro)])
    return cstr(ptr(struct.unpack_from('<Q', ro, 24)[0])), sup
for a in sys.argv[1:]:
    c = int(a, 16); chain = []
    for k in range(6):
        n, s = name(c, k == 0)
        if not n: break
        chain.append(n); c = s
        if not c: break
    print(a, ' -> '.join(chain) or '?')
