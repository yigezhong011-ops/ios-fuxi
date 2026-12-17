#!/usr/bin/env python3
"""dsc-ptrstr.py VM_HEX... : read the 8-byte pointer at VM (low 36 bits) and print the C string it points to."""
import os, struct, sys, mmap
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
subs = []
for f in sorted(os.listdir(C)):
    if not f.startswith('dyld_shared_cache_arm64e') or f.endswith('.symbols'): continue
    fh = open(os.path.join(C, f), 'rb'); h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32); mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
    subs.append((mm, [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]))
def read_vm(vm, n):
    for mm, maps in subs:
        for a, s, fo, mx, ip in maps:
            if a <= vm < a + s: return mm[fo + vm - a: fo + vm - a + n]
for v in sys.argv[1:]:
    p = struct.unpack('<Q', read_vm(int(v, 16), 8))[0] & 0xfffffffff
    s = read_vm(p, 160) or read_vm(p + 0x180000000, 160)
    print(v, hex(p), s.split(b'\0')[0].decode(errors='replace') if s else '?')
