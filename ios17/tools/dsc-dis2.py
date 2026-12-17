#!/usr/bin/env python3
"""dsc-dis2.py VMADDR_HEX BEFORE AFTER : like dsc-dis.py but finds the subfile itself; prints subfile + file offset."""
import os, struct, sys
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
va = int(sys.argv[1], 16); b = int(sys.argv[2]); a = int(sys.argv[3])
for f in sorted(os.listdir(C)):
    if not f.startswith('dyld_shared_cache_arm64e') or f.endswith('.symbols'): continue
    with open(os.path.join(C, f), 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10); fh.seek(mo); raw = fh.read(mc * 32)
        for i in range(mc):
            addr, size, fo, mx, ip = struct.unpack_from('<QQQII', raw, i * 32)
            if addr <= va < addr + size and ip & 4:
                s = va - b; fh.seek(fo + s - addr); code = fh.read(b + a)
                print('# %s fileoff %x' % (f, fo + va - addr))
                for ins in Cs(CS_ARCH_ARM64, CS_MODE_ARM).disasm(code, s):
                    print('%x  %08x  %s %s' % (ins.address, int.from_bytes(ins.bytes, 'little'), ins.mnemonic, ins.op_str))
                sys.exit()
print('not found')
