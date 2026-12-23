#!/usr/bin/env python3
"""dscimg.py 地址…：地址属于共享缓存里哪个库。只读。"""
import struct, sys
A = sys.argv[1:]; sys.argv = ['', '/root/fuxi/cb17/syms.txt']
src = open('/mnt/e/DSH-Fuxi/dump/wsl/dscdis.py').read().split('for spec in')[0]; exec(compile(src, 'd', 'exec'))
m = next(m for b, s, fo, m in M if b == 0x180000000); o, n = struct.unpack_from('<II', m, 0x1c0)
if not n: o, n = struct.unpack_from('<II', m, 24)
R = []
for i in range(n):
    a, _, _, p, _ = struct.unpack_from('<QQQII', m, o + 32 * i); name = m[p:p + 200].split(b'\0')[0].decode()
    h = rd(a, 0x6000); q = 32
    if h[:4] != b'\xcf\xfa\xed\xfe': continue
    for _ in range(struct.unpack_from('<I', h, 16)[0]):
        c1, sz = struct.unpack_from('<II', h, q)
        if c1 == 0x19: R.append((*struct.unpack_from('<QQ', h, q + 24), h[q + 8:q + 24].strip(b'\0').decode(), name))
        q += sz
        if q > 0x5f00: break
for x in A:
    v = int(x, 16); print(x, [(hex(a), hex(s), g, nme) for a, s, g, nme in R if a <= v < a + s and g != '__LINKEDIT'])
