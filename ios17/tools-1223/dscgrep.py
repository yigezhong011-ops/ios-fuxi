#!/usr/bin/env python3
"""dscgrep.py 文字…：在 iOS 17 共享缓存和内核缓存里找字符串，给出地址和文件。只读。"""
H = []
import glob, mmap, struct, sys
for f in sorted(glob.glob('/root/fuxi/ios17/dsc/dyld_shared_cache_arm64e*')) + sys.argv[1].split(','):
    try: H.append(open(f, 'rb')); m = mmap.mmap(H[-1].fileno(), 0, access=mmap.ACCESS_READ)
    except Exception as e: print('跳过', f, e); continue
    R = []
    if m[:4] == b'dyld':
        o, n = struct.unpack_from('<II', m, 16); R = [struct.unpack_from('<QQQ', m, o + 32 * i) for i in range(n)]
    for t in sys.argv[2:]:
        i = -1; k = 0
        while (i := m.find(t.encode(), i + 1)) >= 0 and k < 6:
            k += 1; a = next((hex(b + i - fo) for b, s, fo in R if fo <= i < fo + s), hex(i)); j = m.find(b'\0', i); print(t, f.split('/')[-1], a, m[max(m.rfind(b'\0', 0, i) + 1, i - 40):j][:90])
