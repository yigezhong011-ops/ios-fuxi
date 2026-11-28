#!/usr/bin/env python3
"""Claude 2026-11-28: print the boot args (unixnu.toml) of each boot image. Usage: img-args.py IMG..."""
import os, re, struct, subprocess, sys, tempfile, zlib
env = dict(os.environ, MTOOLS_SKIP_CHECK='1')
for img in sys.argv[1:]:
    try:
        b = open(img, 'rb').read(); ks = struct.unpack_from('<I', b, 8)[0]
        raw = zlib.decompressobj(31).decompress(b[4096:4096 + ks])
        fat = next(m for m in range(0, min(len(raw), 64 << 20), 2) if raw[m+0x52:m+0x5a].startswith(b'FAT32') and raw[m+0x1fe:m+0x200] == b'\x55\xaa')
        w = tempfile.mkdtemp(dir='/root/fuxi'); vol = os.path.join(w, 'vol.img')
        open(vol, 'wb').write(raw[fat:fat + struct.unpack_from('<I', raw, fat + 32)[0] * 512])
        toml = subprocess.run(['mtype', '-i', vol, '::/EFI/UniXNU/unixnu.toml'], capture_output=True, env=env, check=True).stdout.decode()
        ls = subprocess.run(['mdir', '-b', '-i', vol, '::/EFI/UniXNU/Payloads/'], capture_output=True, env=env).stdout.decode().split()
        os.remove(vol); os.rmdir(w)
        m = re.search(r'args = "([^"]*)"', toml)
        print('==', os.path.basename(img)); print('ARGS', m.group(1) if m else '?'); print('PAYLOADS', ' '.join(os.path.basename(x) for x in ls))
    except Exception as e:
        print('==', img, 'ERR', e)
