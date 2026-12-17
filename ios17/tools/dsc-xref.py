#!/usr/bin/env python3
"""dsc-xref.py SUBFILE TARGET_HEX... : ADRP+ADD / ADRP+LDR pairs in the subfile's executable mapping that compute TARGET.
Prints vmaddr and file offset of the ADRP."""
import struct, sys, mmap
p = sys.argv[1]; T = {int(t, 16) for t in sys.argv[2:]}
with open(p, 'rb') as fh:
    h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32)
    mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
maps = [struct.unpack_from('<QQQII', raw, i * 32) for i in range(mc)]
for addr, size, fo, maxp, initp in maps:
    if not (initp & 4): continue
    n = size // 4
    words = struct.unpack_from('<%dI' % n, mm, fo)
    for i in range(n - 6):
        w = words[i]
        if (w & 0x9f000000) != 0x90000000: continue
        rd = w & 31
        imm = ((w >> 29) & 3) | (((w >> 5) & 0x7ffff) << 2)
        if imm & (1 << 20): imm -= 1 << 21
        pc = addr + i * 4
        page = (pc & ~0xfff) + (imm << 12)
        for j in range(1, 6):
            v = words[i + j]
            if (v & 0xffc00000) == 0x91000000 and ((v >> 5) & 31) == rd:  # add imm
                t = page + ((v >> 10) & 0xfff)
            elif (v & 0xffc00000) == 0xf9400000 and ((v >> 5) & 31) == rd:  # ldr x, [rd, imm*8]
                t = page + ((v >> 10) & 0xfff) * 8
            else:
                continue
            if t in T: print('ref', hex(t), 'adrp at vm', hex(pc), 'fileoff', hex(fo + i * 4))
            break
