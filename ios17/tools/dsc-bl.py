#!/usr/bin/env python3
"""dsc-bl.py SUBFILE TARGET_HEX... : BL/B instructions in executable mappings that branch to TARGET."""
import struct, sys, mmap
p = sys.argv[1]; T = {int(t, 16) for t in sys.argv[2:]}
with open(p, 'rb') as fh:
    h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10)
    fh.seek(mo); raw = fh.read(mc * 32)
    mm = mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ)
for i in range(mc):
    addr, size, fo, maxp, initp = struct.unpack_from('<QQQII', raw, i * 32)
    if not (initp & 4): continue
    n = size // 4; words = struct.unpack_from('<%dI' % n, mm, fo)
    for k, w in enumerate(words):
        if (w & 0x7c000000) == 0x14000000:
            imm = w & 0x3ffffff
            if imm & (1 << 25): imm -= 1 << 26
            pc = addr + k * 4
            if pc + imm * 4 in T: print('%s at %x' % ('bl' if w >> 31 else 'b', pc))
