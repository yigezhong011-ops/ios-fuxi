#!/usr/bin/env python3
"""set-kernel.py 源.img 目标.img 旧内核.macho 新内核.macho：复制镜像，只换 FAT 里那份内核，其余文件核对不变。目标已存在就停。"""
import hashlib, importlib.util, os, pathlib, struct, subprocess, sys, tempfile
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py')
rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
src, out, old, new = map(pathlib.Path, sys.argv[1:5]); assert not out.exists(), '目标已存在'
sha = lambda b: hashlib.sha256(b).hexdigest()
raw = rf.read_file(str(src), 'base'); br = rf.parse_boot(raw, str(src)); st = rf.locate_payload(raw, br); d = bytearray(st.payload)
fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
fl = struct.unpack_from('<I', d, fo + 32)[0] * 512; env = dict(os.environ, MTOOLS_SKIP_CHECK='1')
def tree(fat, to):
    to.mkdir(); subprocess.run(['mcopy', '-s', '-n', '-i', str(fat), '::/', str(to)], check=True, env=env, stdout=subprocess.DEVNULL)
    return {str(p.relative_to(to)): sha(p.read_bytes()) for p in sorted(to.rglob('*')) if p.is_file()}
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl]); a = tree(fat, td / 'a'); h = sha(old.read_bytes())
    hit = [k for k, v in a.items() if v == h]; print('旧内核在', hit); assert len(hit) == 1, list(a)
    subprocess.run(['mcopy', '-o', '-i', str(fat), str(new), '::/' + hit[0]], check=True, env=env)
    b = tree(fat, td / 'b'); diff = [k for k in a.keys() | b.keys() if a.get(k) != b.get(k)]; print('文件总数', len(b), '变化', diff)
    assert diff == hit and b[hit[0]] == sha(new.read_bytes())
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL); nf = fat.read_bytes(); assert len(nf) == fl
nd = bytes(d[:fo]) + nf + bytes(d[fo+fl:]); o, _ = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail)
out.write_bytes(o); rf.verify_written(str(out), nd); print(f'已写 {out} | {len(o)} B | sha256={sha(o)}')
