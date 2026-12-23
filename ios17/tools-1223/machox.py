#!/usr/bin/env python3
"""machox.py 程序 xref 文字… | dis 地址[:条数]…：单个 Mach-O（arm64e，链式指针）找引用某段文字的代码，或反汇编并标出文字、方法名、selector。只读。"""
import bisect, re, struct, subprocess, sys
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM
D = open(sys.argv[1], 'rb').read(); q = 32; S = []; X = []
for _ in range(struct.unpack_from('<I', D, 16)[0]):
    c, z = struct.unpack_from('<II', D, q)
    if c == 0x19:
        va, vs, fo, fs = struct.unpack_from('<4Q', D, q + 24); S.append((va, vs, fo, fs))
        for i in range(struct.unpack_from('<I', D, q + 64)[0]):
            o = q + 72 + 80 * i; X.append((D[o:o+16].strip(b'\0').decode(), D[o+16:o+32].strip(b'\0').decode(), *struct.unpack_from('<QQI', D, o + 32)))
    q += z
B = next(v for v, _, f, n in S if f == 0 and n)
def fo(a): return next((a - v + f for v, _, f, n in S if v <= a < v + n), None)
def rd(a, n): o = fo(a); return D[o:o+n] if o is not None else b''
def st(a):
    b = rd(a, 200).split(b'\0')[0]; return b.decode() if 1 < len(b) < 190 and all(9 <= c < 127 for c in b) else ''
def ptr(a):
    b = rd(a, 8)
    if len(b) < 8: return 0
    v = struct.unpack('<Q', b)[0]
    if v >> 62 & 1 and not v >> 63: return 0
    r = v & 0xffffffff if v >> 63 else v & 0x3ffffffff
    return B + r if r < 1 << 32 and r else 0
T = next(x for x in X if x[0] == '__text'); C = Cs(CS_ARCH_ARM64, CS_MODE_ARM)
def objc():
    t = subprocess.run(['ipsw', 'macho', 'info', sys.argv[1], '--objc', '--no-color'], capture_output=True, text=True).stdout; m = {}; cls = ''
    for l in t.splitlines():
        k = re.match(r'@(?:interface|implementation) (\S+)', l); cls = k[1] if k else cls
        k = re.match(r'\s*// (?:IMP|imp)?:? ?(0x[0-9a-f]+)', l) or re.search(r'(0x[0-9a-f]{6,})', l)
        if k and re.search(r'[-+] ?\(', l): m[int(k[1], 16)] = f'{cls} {l.strip()[:110]}'
    return m
N = objc(); K = sorted(N)
def nm(a): i = bisect.bisect_right(K, a) - 1; return f'{N[K[i]]}+{a-K[i]:#x}' if i >= 0 and a - K[i] < 0x3000 else ''
def lab(v):
    if st(v): return f'"{st(v)}"'
    s = st(ptr(v + 16)) if any(x[0] == '__cfstring' and x[2] <= v < x[2] + x[3] for x in X) else ''; return f'@"{s}"' if s else ''
def walk(a, n):
    r = {}; W = struct.unpack(f'<{n}I', rd(a, 4 * n))
    for i, w in enumerate(W):
        pc = a + 4 * i
        if w & 0x9f000000 == 0x90000000: im = ((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3; im -= (im >> 20) << 21; r[w & 31] = ((pc >> 12) + im << 12, i)
        elif w & 0x9f000000 == 0x10000000: im = ((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3; im -= (im >> 20) << 21; yield pc, pc + im, False
        elif w & 0xff000000 == 0x58000000: im = (w >> 5) & 0x7ffff; im -= (im >> 18) << 19; yield pc, pc + 4 * im, True
        elif w & 0xffc00000 in (0x91000000, 0xf9400000):
            b = r.get((w >> 5) & 31); im = (w >> 10) & 0xfff; ld = w >> 22 == 0x3e5
            if b and i - b[1] < 14: yield pc, b[0] + im * (8 if ld else 1), ld
def stub(a):
    for pc, v, ld in walk(a, 6):
        if ld: s = st(ptr(v)); return s and 'sel ' + s
    return ''
if sys.argv[2] == 'xref':
    for t in sys.argv[3:]:
        i = D.find(b'\0' + t.encode() + b'\0') + 1; va = next(v + i - f for v, _, f, n in S if f <= i < f + n)
        hit = {va} | {x[2] + k for x in X if x[0] == '__cfstring' for k in range(0, x[3], 32) if ptr(x[2] + k + 16) == va}
        print(t, hex(va), [hex(h) for h in hit])
        for pc, v, ld in walk(T[2], T[3] // 4):
            if v in hit: print('  ', hex(pc), nm(pc))
else:
    for sp in sys.argv[3:]:
        a, _, n = sp.partition(':'); a = int(a, 16); n = int(n or 120); L = {pc: (v, ld) for pc, v, ld in walk(a, n)}; print('==', hex(a), nm(a))
        for w in C.disasm(rd(a, 4 * n), a):
            t = lab(L[w.address][0]) or (st(ptr(L[w.address][0])) if L[w.address][1] else '') if w.address in L else ''
            if w.mnemonic in ('bl', 'b') and w.op_str.startswith('#'): v = int(w.op_str[1:], 16); t = stub(v) or (nm(v) if not a <= v < a + 4 * n else '')
            print(f'{w.address:x} {w.mnemonic:6} {w.op_str:32} {t}')
