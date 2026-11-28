#!/usr/bin/env python3
"""Claude 2026-11-28: dead-args.py IMG [KERNEL] : for every boot arg of IMG, count where its key appears as a string:
the kernel (CI or the image's), every decompressed addon entry, and the rest of the decompressed boot image (loader, FD, FAT files).
A key found nowhere is read by no code in this image. XNU's own args (debug, -no_slto_panic ...) are in the kernel."""
import os, re, struct, subprocess, sys, tempfile, zlib
img = sys.argv[1]
env = dict(os.environ, MTOOLS_SKIP_CHECK='1')
b = open(img, 'rb').read(); ks = struct.unpack_from('<I', b, 8)[0]
raw = zlib.decompressobj(31).decompress(b[4096:4096 + ks])
fat = next(m for m in range(0, min(len(raw), 64 << 20), 2) if raw[m+0x52:m+0x5a].startswith(b'FAT32') and raw[m+0x1fe:m+0x200] == b'\x55\xaa')
w = tempfile.mkdtemp(dir='/root/fuxi'); vol = os.path.join(w, 'vol.img')
open(vol, 'wb').write(raw[fat:fat + struct.unpack_from('<I', raw, fat + 32)[0] * 512])
def mget(path):
    return subprocess.run(['mtype', '-i', vol, path], capture_output=True, env=env).stdout
toml = mget('::/EFI/UniXNU/unixnu.toml').decode()
args = re.search(r'args = "([^"]*)"', toml).group(1).split()
kernel = open(sys.argv[2], 'rb').read() if len(sys.argv) > 2 else mget('::/EFI/UniXNU/Payloads/kernel.macho')
addon = mget('::/EFI/UniXNU/Payloads/kernel.macho.gpuaddon')
os.remove(vol); os.rmdir(w)
ents = []
n, = struct.unpack_from('<I', addon, 8); o = 24
for _ in range(n):
    pl, mode, size, zs = struct.unpack_from('<IIQQ', addon, o); o += 24
    name = addon[o:o+pl-1].decode(); o += pl + (-pl % 8); z = addon[o:o+zs]; o += zs + (-zs % 8)
    data = z
    for wb in (15, -15, 31):
        try: data = zlib.decompress(z, wb); break
        except zlib.error: pass
    ents.append((name, data))
rest = raw[:fat] + raw[fat:]   # whole decompressed boot image (loader, FD, FAT incl. compressed payload bytes)
total = 0
print(f'{"arg":40} {"len":>4} kernel addon image  where')
for a in args:
    key = a.lstrip('-').split('=')[0]
    kb = key.encode()
    kc = kernel.count(kb)
    hits = [nm for nm, d in ents if kb in d]
    ic = rest.count(kb)
    mark = '' if (kc or hits or ic > 1) else '   <-- not found'
    if mark: total += len(a) + 1
    print(f'{a:40} {len(a)+1:>4} {kc:>6} {len(hits):>5} {ic:>5}  {",".join(os.path.basename(h) for h in hits[:3])}{mark}')
print('args', len(' '.join(args)), 'chars; not found anywhere:', total, 'chars')
