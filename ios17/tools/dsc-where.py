import os, struct, sys
C = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
va = int(sys.argv[1], 16)
for f in sorted(os.listdir(C)):
    if not f.startswith('dyld_shared_cache_arm64e'): continue
    with open(os.path.join(C, f), 'rb') as fh:
        h = fh.read(0x200)
        mo, mc = struct.unpack_from('<II', h, 0x10)
        fh.seek(mo); raw = fh.read(mc * 32)
    for i in range(mc):
        addr, size, fo, mx, ip = struct.unpack_from('<QQQII', raw, i * 32)
        if addr <= va < addr + size: print(f, hex(addr), hex(size), hex(fo), ip)
