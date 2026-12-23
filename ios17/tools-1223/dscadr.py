#!/usr/bin/env python3
"""dscadr.py 符号文件 起 止 目标地址…：找 adr / adrp+add / ldr / CFString 对目标的引用（dscxref.py 漏了 adr）。只读。"""
import struct, sys
src = open('/mnt/e/DSH-Fuxi/dump/wsl/dscdis.py').read().split('for spec in')[0]; exec(compile(src, 'd', 'exec'))
a, z = int(sys.argv[2], 16), int(sys.argv[3], 16); T = {int(x, 16) for x in sys.argv[4:]}
d = rd(a, z - a); n = len(d) // 4; W = struct.unpack(f'<{n}I', d[:n * 4]); P = {}
for i, w in enumerate(W):
    pc = a + 4 * i; v = None
    if w & 0x9f000000 in (0x90000000, 0x10000000):
        im = ((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3; im -= (im >> 20) << 21
        if w >> 31: P[w & 31] = ((pc >> 12) + im << 12, i)
        else: v = pc + im
    elif w & 0xffc00000 in (0x91000000, 0xf9400000):
        q = P.get((w >> 5) & 31); im = (w >> 10) & 0xfff; im = im * 8 if w >> 22 == 0x3e5 else im
        if q and i - q[1] < 20: v = q[0] + im
    if v in T: print(hex(pc), '->', hex(v))
