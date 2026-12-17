#!/usr/bin/env python3
"""dsc-cfs.py ADDR_HEX... : read CFString constants (isa, flags, ptr, len) in the cache and print their text."""
import glob, os, struct, sys
D = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
maps = []
for p in sorted(glob.glob(os.path.join(D, 'dyld_shared_cache_arm64e*'))):
    if p.endswith(('.symbols', '.map', '.atlas')): continue
    with open(p, 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10); fh.seek(mo); mm = fh.read(mc * 32)
        for i in range(mc): a, sz, fo = struct.unpack_from('<QQQ', mm, i * 32); maps.append((a, sz, fo, p))
def read(addr, size):
    for a, sz, fo, p in maps:
        if a <= addr < a + sz:
            with open(p, 'rb') as fh: fh.seek(fo + addr - a); return fh.read(size)
for s in sys.argv[1:]:
    a = int(s, 16); isa, fl, ptr, ln = struct.unpack('<QQQQ', read(a, 32)); low = ptr & 0xfffffffff
    t = low if low >= 0x180000000 else low + 0x180000000
    print(s, repr(read(t, ln)))
