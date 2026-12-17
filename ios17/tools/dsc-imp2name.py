#!/usr/bin/env python3
"""dsc-imp2name.py IMP_HEX... : find relative method list entries (int32 name, types, imp) in .25 whose imp points to IMP.
Selector base is calibrated with a known method (deletePosterConfigurationsMatchingUUID:error: = 0x1cfecbdd0)."""
import os, struct, sys, mmap
import numpy as np
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
files = sorted(f for f in os.listdir(C) if f.startswith('dyld_shared_cache_arm64e') and not f.endswith('.symbols'))
KNOWN = (0x1cfecbdd0, b'deletePosterConfigurationsMatchingUUID:error:')
want = [int(a, 16) for a in sys.argv[1:]]
subs = []
for f in files:
    fh = open(os.path.join(C, f), 'rb'); h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32); mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
    subs.append((f, mm, [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]))
def read_vm(vm, n):
    for f, mm, maps in subs:
        for a, s, fo, mx, ip in maps:
            if a <= vm < a + s: return mm[fo + vm - a: fo + vm - a + n]
def str_vm(sv):
    b = read_vm(sv, 160); return b.split(b'\0')[0].decode(errors='replace') if b else '?'
def find_entries(targets):
    out = []
    for f, mm, maps in subs:
        if not f.endswith('.25'): continue
        for a, s, fo, mx, ip in maps:
            n = s // 4
            arr = np.frombuffer(mm, dtype='<i4', count=n, offset=fo).astype(np.int64)
            pos = a + np.arange(n, dtype=np.int64) * 4
            imp = pos + arr
            for t in targets:
                for k in np.nonzero(imp == t)[0]:
                    if k >= 2:
                        e = int(pos[k - 2]); out.append((t, e, e + int(arr[k - 2]), int(arr[k - 2])))
    return out
base = None
for imp, ent, rel, noff in find_entries([KNOWN[0]]):
    s = str_vm(rel)
    print('known entry', hex(ent), 'rel name ->', s[:60])
    if s.encode() == KNOWN[1]: base = 'rel'
    else:
        # selref style: rel points to a selector reference (8-byte pointer)
        p = read_vm(rel, 8)
        if p:
            v = struct.unpack('<Q', p)[0] & 0xfffffffff
            for cand in (v, v + 0x180000000):
                if str_vm(cand).encode() == KNOWN[1]: base = ('selref', cand - v)
print('mode', base)
for imp, ent, rel, noff in find_entries(want):
    if base == 'rel': name = str_vm(rel)
    elif base:
        p = read_vm(rel, 8); name = str_vm((struct.unpack('<Q', p)[0] & 0xfffffffff) + base[1]) if p else '?'
    else: name = '?'
    print(hex(imp), 'entry', hex(ent), name)
