#!/usr/bin/env python3
"""adt-baseband.py IN OUT : Kerfand ceb99ca make-fuxi-adt.py --baseband, applied to an existing ADT (values verbatim):
  - root compatible gets b'D73AP\\0iPhone15,2\\0AppleARM\\0' in front (MobileGestalt HWModelStr = first entry);
  - /product model = D73AP, /product baseband-chipset = mav16;
  - new root child /baseband (device_type baseband, compatible baseband,n41, class 3, config ten u32 from J121AP; no euicc-chip-id).
launchd loads the cellular CommCenter job only with /baseband (_LimitLoadToDeviceTree baseband). Claude 2026-11-28."""
import struct, sys

def parse(b, o):
    np, nc = struct.unpack_from('<II', b, o); o += 8; props = []
    for _ in range(np):
        k, ln = struct.unpack_from('<32sI', b, o); o += 36
        n = ln & 0x7fffffff
        props.append([k.rstrip(b'\0').decode(), b[o:o + n], ln & 0x80000000]); o += n + (-n % 4)
    kids = []
    for _ in range(nc):
        c, o = parse(b, o); kids.append(c)
    return [props, kids], o

def ser(nd):
    props, kids = nd
    r = struct.pack('<II', len(props), len(kids))
    for k, d, fl in props:
        r += struct.pack('<32sI', k.encode(), len(d) | fl) + d + bytes(-len(d) % 4)
    return r + b''.join(ser(c) for c in kids)

def get(nd, key):
    for p in nd[0]:
        if p[0] == key: return p
    return None

def name(nd):
    p = get(nd, 'name'); return p[1].rstrip(b'\0').decode() if p else ''

def setp(nd, key, val):
    p = get(nd, key)
    if p: p[1] = val; p[2] = 0
    else: nd[0].append([key, val, 0])

b = open(sys.argv[1], 'rb').read()
root, end = parse(b, 0)
assert end == len(b) or not b[end:].strip(b'\0'), ('trailing bytes', end, len(b))
assert ser(root) == b[:end], 'round trip failed'
kids = root[1]
assert not any(name(c) == 'baseband' for c in kids), 'already has /baseband'
comp = get(root, 'compatible')
print('root compatible before:', comp[1].split(b'\0') if comp else None)
# Kerfand 2a1c720 (D17): D73 -> kMav20, ABM declared Mav16 dead. 11-28: J121 hangs SpringBoard on 21H16 (bb5), so
# BBMODEL=D73AP keeps the iPhone identity and Gemini's libTelephonyUtil text-fixup picks Mav16 instead.
import os
model = os.environ.get('BBMODEL', 'J121AP').encode()
pre = model + b'\0iPhone15,2\0AppleARM\0'
setp(root, 'compatible', pre + (comp[1] if comp else b''))
prod = next(c for c in kids if name(c) == 'product')
print('/product model before:', get(prod, 'model'), '-> model', model)
setp(prod, 'model', model + b'\0')
setp(prod, 'baseband-chipset', b'mav16\0')
bb = [[['name', b'baseband\0', 0], ['device_type', b'baseband\0', 0], ['compatible', b'baseband,n41\0', 0],
       ['class', struct.pack('<I', 3), 0],
       ['config', bytes.fromhex('fa000000f401000044480000e8030000640000006400000083000000250000001400000064000000'), 0]], []]
kids.insert(kids.index(prod) + 1, bb)
out = ser(root)
open(sys.argv[2], 'wb').write(out)
r2, _ = parse(out, 0)
print('written', len(b), '->', len(out), 'root children', len(r2[1]), [name(c) for c in r2[1]])
