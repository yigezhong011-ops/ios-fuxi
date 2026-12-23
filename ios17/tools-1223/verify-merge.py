#!/usr/bin/env python3
"""verify-merge.py A.img B.img…：解包每份镜像，列出 FAT 里各文件哈希和启动参数，和第一份比较。"""
import hashlib, importlib.util, os, pathlib, re, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py'); rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
def one(p):
    raw = rf.read_file(p, 'base'); br = rf.parse_boot(raw, p); d = rf.locate_payload(raw, br).payload
    fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa'); fl = struct.unpack_from('<I', d, fo + 32)[0] * 512
    with tempfile.TemporaryDirectory(dir='/root/fuxi') as t:
        t = pathlib.Path(t); (t / 'f').write_bytes(d[fo:fo+fl]); (t / 'x').mkdir()
        subprocess.run(['mcopy', '-s', '-n', '-i', str(t / 'f'), '::/', str(t / 'x')], check=True, env=dict(os.environ, MTOOLS_SKIP_CHECK='1'), stdout=subprocess.DEVNULL)
        fs = {str(q.relative_to(t / 'x')): q.read_bytes() for q in (t / 'x').rglob('*') if q.is_file()}
    a = re.search(r'"([^"\n]*offline-legacy-gop=1[^"\n]*)"', next(v for k, v in fs.items() if k.endswith('unixnu.toml')).decode())[1]
    return hashlib.sha256(d[:fo] + d[fo+fl:]).hexdigest()[:8], {k: (hashlib.sha256(v).hexdigest()[:8], len(v)) for k, v in fs.items()}, a
r = {pathlib.Path(p).name: one(p) for p in sys.argv[1:]}; b = r[pathlib.Path(sys.argv[1]).name]; print('底:', b[1])
for n, (o, f, a) in r.items():
    print(n, '| FAT外', '同' if o == b[0] else '不同', '| 不同文件', {k: v for k, v in f.items() if b[1].get(k) != v}, '| 参数', len(a), '多', set(a.split()) - set(b[2].split()), '少', set(b[2].split()) - set(a.split()))
