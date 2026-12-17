#!/usr/bin/env python3
"""Print subcache file, file offset and 4 bytes at unslid addresses. Usage: dsc-fileoff.py CACHE_DIR ADDR_HEX..."""
import glob, os, struct, sys
d = sys.argv[1]
for s in sys.argv[2:]:
    addr = int(s, 16)
    for p in sorted(glob.glob(os.path.join(d, 'dyld_shared_cache_arm64e*'))):
        if p.endswith(('.symbols', '.map')): continue
        fh = open(p, 'rb'); hh = fh.read(0x200); mo, mc = struct.unpack_from('<II', hh, 0x10); fh.seek(mo); m = fh.read(mc * 32)
        hit = None
        for i in range(mc):
            a, sz, fo, mx, ip = struct.unpack_from('<QQQII', m, i * 32)
            if a <= addr < a + sz: hit = (fo + addr - a, ip)
        if hit:
            fh.seek(hit[0]); print(s, os.path.basename(p), '%x' % hit[0], 'prot', hit[1], fh.read(4).hex()); break
