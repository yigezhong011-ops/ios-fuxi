#!/usr/bin/env python3
"""mgnode.py：iOS 17.7 libMobileGestalt 里读 /product/haptics 的函数，列出它附近用到的文字。只读。"""
import glob, mmap, struct
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM
T = 0x1a1ef7f0b - 13; B = 0x180000000; R = []; H = []
for f in sorted(glob.glob('/root/fuxi/ios17/dsc/dyld_shared_cache_arm64e*')):
    if 'symbols' in f or 'linkedit' in f: continue
    h = open(f, 'rb'); H.append(h); m = mmap.mmap(h.fileno(), 0, access=mmap.ACCESS_READ)
    if m[:4] != b'dyld': continue
    o, n = struct.unpack_from('<II', m, 16)
    for i in range(n): a, s, fo = struct.unpack_from('<QQQ', m, o + 32 * i); R.append((a, s, fo, m))
def rd(a, n):
    for b, s, fo, m in R:
        if b <= a < b + s: return m[fo + a - b: fo + a - b + n]
    return b''
def ptr(a):
    b = rd(a, 8)
    if len(b) < 8: return 0
    v = struct.unpack('<Q', b)[0]
    if v >> 63: return B + (v & 0xffffffff)
    x = v & 0x7ffffffffff; return x if x >= B else B + x
def st(a):
    b = rd(a, 90).split(b'\0')[0]; return b.decode() if len(b) > 1 and all(32 <= c < 127 for c in b) else ''
def lab(v): s = st(v); return f'"{s}"' if s and v < 0x1f0000000 else (f'@"{st(ptr(v + 16))}"' if st(ptr(v + 16)) else '')
print('样例', lab(0x1f1039d50), lab(0x1f103df90), lab(0x1f103f570))
CF = [a - 16 for a in range(0x1f1034000, 0x1f1044000, 8) if ptr(a) == T]; print('节点 CFString', [hex(x) for x in CF])
a0, z0 = 0x1a1e85000, 0x1a1ef4000; W = struct.unpack(f'<{(z0-a0)//4}I', rd(a0, z0 - a0)); P = {}; L = {}
for i, w in enumerate(W):
    pc = a0 + 4 * i; v = None
    if w & 0x9f000000 in (0x90000000, 0x10000000):
        im = ((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3; im -= (im >> 20) << 21
        if w >> 31: P[w & 31] = ((pc >> 12) + im << 12, i)
        else: v = pc + im
    elif w & 0xffc00000 == 0x91000000:
        q = P.get((w >> 5) & 31)
        if q and i - q[1] < 20: v = q[0] + ((w >> 10) & 0xfff)
    if v: L[pc] = v
hit = [p for p, v in L.items() if v in CF or v == T]; print('引用', [hex(x) for x in hit])
for h in hit:
    i = (h - a0) // 4
    while W[i] != 0xd503237f and i > 0: i -= 1
    print('== 函数', hex(a0 + 4 * i))
    for w in Cs(CS_ARCH_ARM64, CS_MODE_ARM).disasm(rd(a0 + 4 * i, 360), a0 + 4 * i):
        if w.address in L or w.mnemonic in ('bl', 'cbz', 'cbnz', 'cmp', 'ret', 'retab'): print(f'{w.address:x} {w.mnemonic} {w.op_str} {lab(L[w.address]) if w.address in L else ""}')
        if w.mnemonic in ('ret', 'retab'): break
