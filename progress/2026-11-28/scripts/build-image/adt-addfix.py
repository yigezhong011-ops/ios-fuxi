#!/usr/bin/env python3
"""adt-addfix.py BASE.img KDIR FIXUP... : KDIR/kernel.macho + KDIR/kernel.macho.adt = BASE's, with FIXUPs appended to /chosen/text-fixups.
Then: make-ci-image.py BASE KDIR ADDON_DIR OUT"""
import os, struct, subprocess, sys
base, kd, fx = sys.argv[1], sys.argv[2], sys.argv[3:]
os.makedirs(kd, exist_ok=True)
# 11-28: BASE may also be an .adt file (edited in place into KDIR/kernel.macho.adt; kernel untouched), for build-all3 FIXUP=
if base.endswith('.adt'):
    adt = open(base, 'rb').read()
else:
    for n in ('kernel.macho', 'kernel.macho.adt'):
        subprocess.run(['python3', '-I', '/mnt/e/DSH-Fuxi/dump/wsl/img-get.py', base, n, os.path.join(kd, n)], check=True, capture_output=True)
    adt = open(os.path.join(kd, 'kernel.macho.adt'), 'rb').read()
def node(at):
    np_, nc = struct.unpack_from('<II', adt, at); p = at + 8; props = []
    for _ in range(np_):
        name = adt[p:p + 32]; sz, = struct.unpack_from('<I', adt, p + 32); ln = sz & 0x7fffffff
        props.append([name, sz & 0x80000000, adt[p + 36:p + 36 + ln]]); p += 36 + ((ln + 3) & ~3)
    kids = []
    for _ in range(nc):
        kid, p = node(p); kids.append(kid)
    return [props, kids], p
def ser(n):
    props, kids = n; out = struct.pack('<II', len(props), len(kids))
    for name, fl, v in props:
        out += name + struct.pack('<I', len(v) | fl) + v + b'\0' * (((len(v) + 3) & ~3) - len(v))
    return out + b''.join(ser(c) for c in kids)
root, end = node(0); assert end == len(adt) and ser(root) == adt
nm = lambda n: next((v.rstrip(b'\0') for name, fl, v in n[0] if name.rstrip(b'\0') == b'name'), b'')
chosen = next(c for c in root[1] if nm(c) == b'chosen')
tf = next(p for p in chosen[0] if p[0].rstrip(b'\0') == b'text-fixups')
old = [s for s in tf[2].split(b'\0') if s]
tf[2] = b'\0'.join(old + [f.encode() for f in fx]) + b'\0\0'
open(os.path.join(kd, 'kernel.macho.adt'), 'wb').write(ser(root))
print('text-fixups:', *[s.decode() for s in tf[2].split(b'\0') if s], sep='\n  ')
