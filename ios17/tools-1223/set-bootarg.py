#!/usr/bin/env python3
"""set-bootarg.py 源.img 目标.img arg=val [--dry]
复制镜像，只在 ::/EFI/UniXNU/unixnu.toml 的启动参数末尾加一个参数，其余负载逐字节不变。目标已存在就停。
镜像解包/重打包沿用 pack-mall10g.py 的方法。"""
import hashlib, importlib.util, os, pathlib, re, struct, subprocess, sys, tempfile
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py')
rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
src, out, arg = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
assert re.fullmatch(r'[a-z0-9-]+=[0-9A-Za-z]+', arg)
raw = rf.read_file(str(src), 'base'); br = rf.parse_boot(raw, str(src)); st = rf.locate_payload(raw, br)
d = bytearray(st.payload)
fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
fl = struct.unpack_from('<I', d, fo + 32)[0] * 512
env = dict(os.environ, MTOOLS_SKIP_CHECK='1'); T = '::/EFI/UniXNU/unixnu.toml'
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl])
    subprocess.run(['mcopy', '-n', '-i', str(fat), T, str(td / 't')], check=True, env=env)
    t = (td / 't').read_bytes().decode()
    m = [x for x in re.finditer(r'"([^"\n]*offline-legacy-gop=1[^"\n]*)"', t)]
    print(f'含启动参数的字符串 {len(m)} 处')
    assert len(m) == 1, t[:3000]
    o = m[0][1]; assert arg.split('=')[0] + '=' not in o, '参数已存在'
    n = o.rstrip() + ' ' + arg
    for x in sys.argv[4:]:  # --drop=参数=值：同时去掉一个现有参数
        if x.startswith('--drop='):
            assert n.split().count(x[7:]) == 1, x
            n = ' '.join(t for t in n.split() if t != x[7:])
    print(f'参数长度 {len(o.rstrip())} -> {len(n)}')
    assert len(n) <= 980, '超过 980 字节槽位'
    if '--dry' in sys.argv: print(n); sys.exit()
    assert not out.exists(), '目标已存在'
    (td / 't').write_bytes((t[:m[0].start(1)] + n + t[m[0].end(1):]).encode())
    subprocess.run(['mcopy', '-o', '-i', str(fat), str(td / 't'), T], check=True, env=env)
    subprocess.run(['mcopy', '-n', '-i', str(fat), T, str(td / 'v')], check=True, env=env)
    assert (td / 'v').read_bytes() == (td / 't').read_bytes()
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL)
    nf = fat.read_bytes(); assert len(nf) == fl
nd = bytes(d[:fo]) + nf + bytes(d[fo+fl:])
o, _ = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail)
out.write_bytes(o); rf.verify_written(str(out), nd)
print(f'已写 {out} | {len(o)} B | sha256={hashlib.sha256(o).hexdigest()}')
