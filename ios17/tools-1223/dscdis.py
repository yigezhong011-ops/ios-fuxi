#!/usr/bin/env python3
"""dscdis.py 符号文件 地址[:条数]…：轻量反汇编 iOS 17 共享缓存（只读，占用内存小），标出函数名、字符串和 ObjC 选择子桩。"""
import bisect, glob, mmap, re, struct, sys
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM
M = []
for f in sorted(glob.glob('/root/fuxi/ios17/dsc/dyld_shared_cache_arm64e*')):
    if f.endswith(('.symbols', '.map', '.a2s')): continue
    try: h = open(f, 'rb'); m = mmap.mmap(h.fileno(), 0, access=mmap.ACCESS_READ)
    except Exception: continue
    if m[:4] != b'dyld': continue
    o, n = struct.unpack_from('<II', m, 16)
    for i in range(n):
        a, s, fo = struct.unpack_from('<QQQ', m, o + 32 * i); M.append((a, s, fo, m))
def rd(a, n):
    for b, s, fo, m in M:
        if b <= a < b + s: return m[fo + a - b:fo + a - b + n]
    return b''
def st(a):
    b = rd(a, 200).split(b'\0')[0]
    return b.decode() if 2 < len(b) < 190 and all(9 <= c < 127 for c in b) else ''
S = sorted((int(m[1], 16), m[2]) for m in re.finditer(r'(0x[0-9a-f]+):.*?\)\s.*?\t(\S.*?)\t', open(sys.argv[1], errors='replace').read())); K = [a for a, _ in S]
def nm(a):
    i = bisect.bisect_right(K, a) - 1
    return S[i][1] + (f'+{a - S[i][0]:#x}' if a != S[i][0] else '') if i >= 0 and a - S[i][0] < 0x4000 else ''
c = Cs(CS_ARCH_ARM64, CS_MODE_ARM)
def stub(a):
    r = {}
    for w in c.disasm(rd(a, 24), a):
        p = w.op_str.replace('#', '').split(', ')
        if w.mnemonic == 'adrp': r[p[0]] = int(p[1], 16)
        elif w.mnemonic == 'add' and p[1] in r:
            try: r[p[0]] = r[p[1]] + int(p[2], 16)
            except Exception: pass
            if st(r.get(p[0], 0)): return 'sel ' + st(r[p[0]])
    return ''
for spec in sys.argv[2:]:
    a, _, n = spec.partition(':'); a = int(a, 16); print(f'== {a:#x} {nm(a)}'); r = {}
    for k, w in enumerate(c.disasm(rd(a, 4 * int(n or 160)), a)):
        t = ''; p = [x.strip('[]!') for x in w.op_str.replace('#', '').split(', ')]
        try:
            if w.mnemonic == 'adrp': r[p[0]] = int(p[1], 16)
            elif w.mnemonic == 'add' and p[1] in r and len(p) == 3: r[p[0]] = r[p[1]] + int(p[2], 16); v = r[p[0]]; t = nm(v) if not st(v) else '"' + st(v) + '"'
            if w.mnemonic == 'add' and p[1] in r and not t:
                q = struct.unpack('<Q', rd(r[p[0]] + 16, 8))[0]; q = 0x180000000 + (q & 0x3ffffffff) if q >> 40 else q; t = '@' + st(q) if st(q) else ''
            elif w.mnemonic in ('bl', 'b') or w.mnemonic.startswith(('cb', 'tb', 'b.')):
                v = int(p[-1], 16); t = ('' if a <= v < a + 4 * int(n or 160) else nm(v)) or (stub(v) if w.mnemonic in ('bl', 'b') else '')
        except Exception: pass
        print(f'{w.address:x} {w.mnemonic:7} {w.op_str:36} {t}')
        if w.mnemonic in ('retab', 'ret', 'retaa'): break
