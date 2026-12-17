#!/usr/bin/env python3
"""dsc-selbase.py KNOWN_ENTRY_HEX KNOWN_NAME ENTRY_HEX... : selector-direct base = vm(KNOWN_NAME) - nameoff(KNOWN_ENTRY); print names of ENTRYs."""
import os, struct, sys, mmap
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
files = sorted(f for f in os.listdir(C) if f.startswith('dyld_shared_cache_arm64e') and not f.endswith('.symbols'))
subs = []
for f in files:
    fh = open(os.path.join(C, f), 'rb'); h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32); mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
    subs.append((f, mm, [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]))
def read_vm(vm, n):
    for f, mm, maps in subs:
        for a, s, fo, mx, ip in maps:
            if a <= vm < a + s: return mm[fo + vm - a: fo + vm - a + n]
def noff(e): return struct.unpack('<i', read_vm(e, 4))[0]
ke = int(sys.argv[1], 16); kn = sys.argv[2].encode() + b'\0'
bases = []
for f, mm, maps in subs:
    i = mm.find(kn)
    while i >= 0:
        if mm[i - 1] == 0:
            for a, s, fo, mx, ip in maps:
                if fo <= i < fo + s: bases.append(a + i - fo - noff(ke))
        i = mm.find(kn, i + 1)
print('bases', [hex(b) for b in bases])
for b in bases:
    for e in sys.argv[3:]:
        e = int(e, 16); v = read_vm(b + noff(e), 120)
        print(hex(b), hex(e), v.split(b'\0')[0].decode(errors='replace') if v else '?')
