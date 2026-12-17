#!/usr/bin/env python3
"""i17-pack.py BASE.img OUT.img [--kernel kernel.macho] [--fix name,off,old,new ...]: iOS 17 image (gzip payload) with another kernel
and/or extra /chosen/text-fixups. Every other payload file, the arguments and the rest of the image stay byte-identical (checked)."""
import argparse, hashlib, importlib.util, os, pathlib, struct, subprocess, sys, tempfile
s = importlib.util.spec_from_file_location('repack_fv', '/mnt/d/Codex/repack-fv.py'); rf = importlib.util.module_from_spec(s); sys.modules['repack_fv'] = rf; s.loader.exec_module(rf)
ap = argparse.ArgumentParser(); ap.add_argument('base'); ap.add_argument('out'); ap.add_argument('--kernel'); ap.add_argument('--fix', action='append', default=[]); a = ap.parse_args()
raw = rf.read_file(a.base, 'base'); br = rf.parse_boot(raw, a.base); st = rf.locate_payload(raw, br); d = st.payload
fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
fl = struct.unpack_from('<I', d, fo + 32)[0] * 512; env = dict(os.environ, MTOOLS_SKIP_CHECK='1'); P = '::/EFI/UniXNU/Payloads/'
def files(img):
    r = {}
    for n in subprocess.run(['mdir', '-/', '-b', '-i', str(img), '::/'], check=True, env=env, capture_output=True, text=True).stdout.split('\n'):
        if n and not n.endswith('/'): r[n] = hashlib.sha256(subprocess.run(['mtype', '-i', str(img), n], check=True, env=env, capture_output=True).stdout).hexdigest()
    return r
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl]); before = files(fat); want = set()
    if a.kernel:
        k = pathlib.Path(a.kernel).read_bytes(); assert k[:4] == b'\xcf\xfa\xed\xfe'
        subprocess.run(['mdel', '-i', str(fat), P + 'kernel.macho'], check=True, env=env)
        subprocess.run(['mcopy', '-i', str(fat), a.kernel, P + 'kernel.macho'], check=True, env=env); want.add(P + 'kernel.macho'); print('kernel', len(k))
    if a.fix:
        subprocess.run(['mcopy', '-n', '-i', str(fat), P + 'kernel.macho.adt', str(td / 'base.adt')], check=True, env=env)
        subprocess.run(['python3', '-I', '/mnt/e/DSH-Fuxi/dump/wsl/adt-addfix.py', str(td / 'base.adt'), str(td / 'k'), *a.fix], check=True, stdout=subprocess.DEVNULL)
        n = td / 'k/kernel.macho.adt'; print('adt', (td / 'base.adt').stat().st_size, '->', n.stat().st_size)
        ls = subprocess.run(['python3', '-I', '/mnt/e/DSH-Fuxi/dump/wsl/adt-fixups-ls.py', str(n)], check=True, capture_output=True, text=True).stdout.split(); assert len(ls) <= 32 and all(f in ls for f in a.fix); print('fixups', len(ls))
        subprocess.run(['mcopy', '-o', '-i', str(fat), str(n), P + 'kernel.macho.adt'], check=True, env=env); want.add(P + 'kernel.macho.adt')
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL); after = files(fat)
    assert before.keys() == after.keys(); ch = {n for n in before if before[n] != after[n]}; print('changed', sorted(ch)); assert ch <= want
    nf = fat.read_bytes(); assert len(nf) == fl; nd = bytes(d[:fo]) + nf + bytes(d[fo+fl:])
    o, ks = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail); open(a.out, 'wb').write(o); rf.verify_written(a.out, nd)
    print('WROTE', a.out, len(o), 'sha', hashlib.sha256(o).hexdigest()[:8])
