#!/usr/bin/env python3
"""dscstub.py 符号文件 桩地址…：跟着跳转桩找到真正函数，并按符号文件给出名字。"""
import struct, sys
src = open('/mnt/e/DSH-Fuxi/dump/wsl/dscdis.py').read().split('for spec in')[0]; exec(compile(src, 'd', 'exec'))
def go(a):
    r = {}
    for w in c.disasm(rd(a, 32), a):
        p = [x.strip('[]!') for x in w.op_str.replace('#', '').split(', ')]
        if w.mnemonic == 'adrp': r[p[0]] = int(p[1], 16)
        elif w.mnemonic == 'add' and p[1] in r: r[p[0]] = r[p[1]] + int(p[2], 16)
        elif w.mnemonic == 'ldr' and p[1] in r:
            q = struct.unpack('<Q', rd(r[p[1]] + (int(p[2], 16) if len(p) > 2 else 0), 8) or b'\0' * 8)[0]; r[p[0]] = 0x180000000 + (q & 0xffffffff) if q >> 63 else q & 0x3ffffffff
        elif w.mnemonic == 'b': return int(p[0], 16)
        elif w.mnemonic.startswith('br'): return r.get(p[0], 0)
for x in sys.argv[2:]:
    a = int(x, 16); t = go(a); print(x, '->', hex(t or 0), nm(t) if t else '')
