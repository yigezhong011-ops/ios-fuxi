#!/usr/bin/env python3
"""dsc-selref.py NAME... : vm of selector string NAME and the 8-byte selector references pointing to it (any subfile)."""
import os, struct, sys, mmap
import numpy as np
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
files = sorted(f for f in os.listdir(C) if f.startswith('dyld_shared_cache_arm64e') and not f.endswith('.symbols'))
subs = []
for f in files:
    fh = open(os.path.join(C, f), 'rb'); h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32); mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
    subs.append((f, mm, [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]))
for name in sys.argv[1:]:
    want = b'\0' + name.encode() + b'\0'; svs = []
    for f, mm, maps in subs:
        i = mm.find(want)
        while i >= 0:
            for a, s, fo, mx, ip in maps:
                if fo <= i + 1 < fo + s: svs.append(a + i + 1 - fo)
            i = mm.find(want, i + 1)
    print(name, 'string vm', [hex(v) for v in svs])
    for f, mm, maps in subs:
        for a, s, fo, mx, ip in maps:
            if ip & 4: continue
            n = s // 8
            arr = np.frombuffer(mm, dtype='<u8', count=n, offset=fo) & np.uint64(0xfffffffff)
            for v in svs:
                for k in np.nonzero(arr == np.uint64(v))[0]:
                    print('  selref', f, hex(a + int(k) * 8))
