#!/usr/bin/env python3
"""addon-swap.py BASE_ADDON CI_ADDON OUT_ADDON PREFIX...: BASE's entries, with every entry whose name starts with one of the
PREFIXes taken from CI instead (Claude 2026-11-27: change only the Metal plugin when comparing GPU builds)."""
import struct, sys
def entries(a):
    assert a[:8] == b'NGPUADD2'; n, = struct.unpack_from('<I', a, 8); assert struct.unpack_from('<Q', a, 16)[0] == len(a)
    at, res = 24, []
    for _ in range(n):
        nb, mode, size, packed = struct.unpack_from('<IIQQ', a, at); s = at; at += 24
        name = a[at:at + nb - 1].decode(); at += (nb + 7) & ~7; at += (packed + 7) & ~7
        res.append((name, a[s:at]))
    assert at == len(a); return res
base, ci, out, *pre = sys.argv[1:]
b = entries(open(base, 'rb').read()); c = entries(open(ci, 'rb').read())
take = lambda n: any(n.startswith(p) for p in pre)
res = [(n, blob) for n, blob in b if not take(n)] + [(n, blob) for n, blob in c if take(n)]
body = b''.join(blob for _, blob in res)
a = b'NGPUADD2' + struct.pack('<IIQ', len(res), 0, 24 + len(body)) + body
entries(a); open(out, 'wb').write(a)
print('swapped in from CI:', [n for n, _ in c if take(n)])
