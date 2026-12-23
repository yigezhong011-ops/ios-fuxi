#!/usr/bin/env python3
"""set-adt-haptics.py 源.img 目标.img：只在设备树 /product 下加 haptics 节点（closed-loop、supports-3rd-party-haptics、power-control-features；iOS 17.7 libMobileGestalt 按 md5 哈希核对过字段名）。"""
import hashlib, importlib.util, os, pathlib, struct, subprocess, sys, tempfile
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py')
rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
src, out = map(pathlib.Path, sys.argv[1:3]); assert not out.exists(), '目标已存在'
sha = lambda b: hashlib.sha256(b).hexdigest()
def parse(a, o=0):
    np, nc = struct.unpack_from('<II', a, o); o += 8; props = []
    for _ in range(np):
        ln = struct.unpack_from('<I', a, o + 32)[0]; n = 36 + (((ln & 0x7fffffff) + 3) & ~3); props.append(a[o:o+n]); o += n
    kids = []
    for _ in range(nc): k, o = parse(a, o); kids.append(k)
    return (props, kids), o
def emit(n): return struct.pack('<II', len(n[0]), len(n[1])) + b''.join(n[0]) + b''.join(map(emit, n[1]))
key = lambda p: p[:32].split(b'\0')[0].decode()
val = lambda n, k: next((p[36:36 + (struct.unpack_from('<I', p, 32)[0] & 0x7fffffff)] for p in n[0] if key(p) == k), None)
name = lambda n: (val(n, 'name') or b'').split(b'\0')[0].decode()
def patch(a):
    root, end = parse(a); assert emit(root) == a[:end], '解析后重写不一致'
    pr = next(k for k in root[1] if name(k) == 'product'); assert not any(name(k) == 'haptics' for k in pr[1])
    P = lambda n, v: n.ljust(32, b'\0') + struct.pack('<I', len(v)) + v + b'\0' * (-len(v) % 4)
    u = lambda v: struct.pack('<I', v)
    pr[1].append(([P(b'name', b'haptics\0'), P(b'closed-loop', u(1)), P(b'supports-3rd-party-haptics', u(1)), P(b'power-control-features', u(2))], []))
    return emit(root) + a[end:]
raw = rf.read_file(str(src), 'base'); br = rf.parse_boot(raw, str(src)); st = rf.locate_payload(raw, br); d = bytearray(st.payload)
fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
fl = struct.unpack_from('<I', d, fo + 32)[0] * 512; env = dict(os.environ, MTOOLS_SKIP_CHECK='1'); T = 'EFI/UniXNU/Payloads/kernel.macho.adt'
def tree(fat, to):
    to.mkdir(); subprocess.run(['mcopy', '-s', '-n', '-i', str(fat), '::/', str(to)], check=True, env=env, stdout=subprocess.DEVNULL)
    return {str(p.relative_to(to)): p.read_bytes() for p in sorted(to.rglob('*')) if p.is_file()}
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl]); a = tree(fat, td / 'a'); new = patch(a[T])
    (td / 'n').write_bytes(new); subprocess.run(['mcopy', '-o', '-i', str(fat), str(td / 'n'), '::/' + T], check=True, env=env)
    b = tree(fat, td / 'b'); assert [k for k in a.keys() | b.keys() if a.get(k) != b.get(k)] == [T] and b[T] == new
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL); nf = fat.read_bytes(); assert len(nf) == fl
    print('设备树', len(a[T]), '->', len(new), [[key(q) for q in k[0]] for k in next(k for k in parse(new)[0][1] if name(k) == 'product')[1]])
nd = bytes(d[:fo]) + nf + bytes(d[fo+fl:]); o, _ = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail)
out.write_bytes(o); rf.verify_written(str(out), nd); print(f'已写 {out.name} | {len(o)} B | sha256={sha(o)}')
