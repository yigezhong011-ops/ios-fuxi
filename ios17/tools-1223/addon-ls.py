#!/usr/bin/env python3
"""addon-ls.py 镜像 [正则]：列出插件包里的文件、sha 前 8、含哪些标记字符串，并核对 CDHash 是否在信任名单。只读。"""
import hashlib, os, pathlib, re, subprocess, sys, tempfile
src = pathlib.Path('/mnt/e/DSH-Fuxi/dump/wsl/pack-mall3a-aid.py').read_text().split("    old = entries((td / 'gpuaddon').read_bytes())")[0]
img = sys.argv[1]; pat = re.compile(sys.argv[2] if len(sys.argv) > 2 else '.')
body = '''    tc = (td / 'trustcache').read_bytes()
    for n, mode, z, _ in entries((td / 'gpuaddon').read_bytes()):
        if not pat.search(n): continue
        b = zlib.decompress(z); t = ''
        if b[:4] == b'\\xcf\\xfa\\xed\\xfe':
            q = td / 'one'; q.write_bytes(b); h = cd.cdhash_of(q); t = f'cd {h.hex()[:8]} 信任={h in tc}'
        marks = [m.decode() for m in (b'Actuator', b'FuxiTorch', b'DYLD_INSERT_LIBRARIES') if m in b]
        print(f'{n} {oct(mode)} {len(b)} sha {hashlib.sha256(b).hexdigest()[:8]} {t} {marks}')
'''
g = {'__name__': 'x', 'pat': pat, 'hashlib': hashlib}
sys.argv = ['x', img, img, '/root/fuxi/none.img']
exec(compile(src.replace("assert dylib_bytes[:4] == b'\xcf\xfa\xed\xfe', 'not a 64-bit Mach-O dylib'", 'pass').replace("assert dylib_bytes[:4] == b'\\xcf\\xfa\\xed\\xfe', 'not a 64-bit Mach-O dylib'", 'pass') + body, 'ls', 'exec'), g)
