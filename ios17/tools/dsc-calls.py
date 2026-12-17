#!/usr/bin/env python3
"""List the bl targets in [START, START+LEN) of the dyld cache and resolve objc_msgSend$sel stubs to selector names.
Usage: dsc-calls.py CACHE_DIR START_HEX LEN_HEX"""
import glob, os, struct, sys
d, start, ln = sys.argv[1], int(sys.argv[2], 16), int(sys.argv[3], 16)
maps = []
for p in sorted(glob.glob(os.path.join(d, 'dyld_shared_cache_arm64e*'))):
    if p.endswith(('.symbols', '.map')): continue
    fh = open(p, 'rb'); hh = fh.read(0x200); mo, mc = struct.unpack_from('<II', hh, 0x10); fh.seek(mo); m = fh.read(mc * 32)
    for i in range(mc):
        a, sz, fo = struct.unpack_from('<QQQ', m, i * 32); maps.append((a, sz, fo, fh))
def read(addr, n):
    for a, sz, fo, fh in maps:
        if a <= addr < a + sz: fh.seek(fo + addr - a); return fh.read(n)
    return None
def cstr(addr):
    b = read(addr, 200); return b.split(b'\0')[0].decode(errors='replace') if b else '?'
def sx(v, bits): return v - (1 << bits) if v & (1 << (bits - 1)) else v
def stub(t):
    w = struct.unpack('<4I', read(t, 16)); x1 = None
    for k, ins in enumerate(w):
        pc = t + 4 * k
        if ins & 0x9f000000 == 0x90000000:  # adrp
            imm = sx(((ins >> 29) & 3) | (((ins >> 5) & 0x7ffff) << 2), 21) << 12; page = (pc & ~0xfff) + imm; rd = ins & 31
        elif ins & 0xffc00000 == 0xf9400000 and x1 is None:  # ldr xN, [xN, #imm]
            ptr = page + ((ins >> 10) & 0xfff) * 8; x1 = struct.unpack('<Q', read(ptr, 8))[0] & 0xfffffffff
    return cstr(x1) if x1 else None
code = read(start, ln)
for k in range(0, ln, 4):
    ins, = struct.unpack_from('<I', code, k); pc = start + k
    if ins & 0xfc000000 == 0x94000000:
        t = pc + (sx(ins & 0x3ffffff, 26) << 2)
        try: s = stub(t)
        except Exception as e: s = 'err %s' % e
        print('%x: bl %x %s' % (pc, t, s))
