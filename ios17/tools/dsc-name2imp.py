#!/usr/bin/env python3
"""dsc-name2imp.py SELNAME [SELBASE_HEX] : relative method list entries in .25 whose selector-direct name is SELNAME -> IMP."""
import os, struct, sys, mmap
import numpy as np
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
base = int(sys.argv[2], 16) if len(sys.argv) > 2 else 0x1819eb655
subs = []
for f in sorted(os.listdir(C)):
    if not f.startswith('dyld_shared_cache_arm64e') or f.endswith('.symbols'): continue
    fh = open(os.path.join(C, f), 'rb'); h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32); mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
    subs.append((f, mm, [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]))
want = b'\0' + sys.argv[1].encode() + b'\0'; noffs = set()
for f, mm, maps in subs:
    i = mm.find(want)
    while i >= 0:
        for a, s, fo, mx, ip in maps:
            if fo <= i + 1 < fo + s: noffs.add(a + i + 1 - fo - base)
        i = mm.find(want, i + 1)
noffs = {n for n in noffs if -2**31 <= n < 2**31}
print('name offsets', [hex(n) for n in noffs])
for f, mm, maps in subs:
    if not f.endswith('.25'): continue
    for a, s, fo, mx, ip in maps:
        n = s // 4
        arr = np.frombuffer(mm, dtype='<i4', count=n, offset=fo).astype(np.int64)
        for no in noffs:
            for k in np.nonzero(arr == no)[0]:
                if k + 2 < n:
                    imp = a + (int(k) + 2) * 4 + int(arr[k + 2])
                    print('entry', hex(a + int(k) * 4), 'imp', hex(imp))
