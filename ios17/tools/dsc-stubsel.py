#!/usr/bin/env python3
"""dsc-stubsel.py STUB_HEX... : objc_msgSend$sel stubs (adrp x1; ldr x1,[x1,#imm]) -> selector name."""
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
    pc = int(v, 16); w0, w1 = struct.unpack('<II', read_vm(pc, 8))
    if (w0 & 0x9f00001f) != 0x90000001: print(v, 'not a selector stub', hex(w0)); continue
    imm = ((w0 >> 29) & 3) | (((w0 >> 5) & 0x7ffff) << 2)
    if imm & (1 << 20): imm -= 1 << 21
    ref = (pc & ~0xfff) + (imm << 12) + ((w1 >> 10) & 0xfff) * 8
    p = struct.unpack('<Q', read_vm(ref, 8))[0] & 0xfffffffff
    s = read_vm(p, 160)
    print(v, s.split(b'\0')[0].decode(errors='replace') if s else '?')
