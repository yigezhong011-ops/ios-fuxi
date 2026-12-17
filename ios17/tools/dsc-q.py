#!/usr/bin/env python3
"""dsc-q.py ADDR_HEX [N] : hex qwords at a cache address, each decoded as a cache pointer (low 36 bits + 0x180000000 if small)."""
import glob, os, struct, sys
D = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
for p in sorted(glob.glob(os.path.join(D, 'dyld_shared_cache_arm64e*'))):
    if p.endswith(('.symbols', '.map', '.atlas')): continue
    with open(p, 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10); fh.seek(mo); mm = fh.read(mc * 32)
        for i in range(mc):
            a, sz, fo = struct.unpack_from('<QQQ', mm, i * 32); addr = int(sys.argv[1], 16)
            if a <= addr < a + sz:
                fh.seek(fo + addr - a); n = int(sys.argv[2]) if len(sys.argv) > 2 else 4
                for k in range(n):
                    q, = struct.unpack('<Q', fh.read(8)); low = q & 0xfffffffff
                    print('%x: %016x -> %x' % (addr + 8 * k, q, low + 0x180000000 if low < 0x180000000 else low))
                sys.exit()
