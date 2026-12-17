#!/usr/bin/env python3
"""Print bytes/C string at unslid ADDR in a dyld cache dir (main + subcaches). Usage: dsc-cstr.py CACHE_DIR ADDR_HEX [N]"""
import glob, os, struct, sys
d, addr = sys.argv[1], int(sys.argv[2], 16); n = int(sys.argv[3]) if len(sys.argv) > 3 else 96
for f in sorted(glob.glob(os.path.join(d, 'dyld_shared_cache_arm64e*'))):
    if f.endswith('.symbols') or f.endswith('.map'): continue
    with open(f, 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
        fh.seek(mo); m = fh.read(mc * 32)
        for i in range(mc):
            a, sz, fo = struct.unpack_from('<QQQ', m, i * 32)
            if a <= addr < a + sz:
                fh.seek(fo + addr - a); b = fh.read(n)
                print(os.path.basename(f), hex(a)); print(b.hex()); print(b.split(b'\0')[0]); sys.exit()
print('not mapped')
