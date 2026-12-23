#!/usr/bin/env python3
"""fat-free.py 镜像…：FAT32 空闲簇里还剩多少非零旧数据（解释镜像压缩后大小差异）。只读。"""
import importlib.util, struct, sys
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py'); rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
for p in sys.argv[1:]:
    raw = rf.read_file(p, 'base'); br = rf.parse_boot(raw, p); d = rf.locate_payload(raw, br).payload
    f = next(m for m in range(0, 64 << 20, 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
    spc = d[f+13]; rsv, = struct.unpack_from('<H', d, f+14); nf = d[f+16]; tot, fz = struct.unpack_from('<II', d, f+32)
    data = f + (rsv + nf*fz)*512; cs = spc*512; n = (tot - rsv - nf*fz)//spc; fat = struct.unpack_from(f'<{n+2}I', d, f + rsv*512)
    free = [c for c in range(2, n+2) if fat[c] & 0xfffffff == 0]; dirty = sum(any(d[data+(c-2)*cs:data+(c-1)*cs]) for c in free)
    print(p.split('/')[-1], '空闲', len(free)*cs >> 20, 'MB 其中旧数据', dirty*cs >> 20, 'MB')
