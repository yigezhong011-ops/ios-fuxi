#!/usr/bin/env python3
"""nm17-extract.py IMG OUTDIR: writes the NativeAdrenoMetal.bundle that is inside an iOS 17 image to OUTDIR (must not exist)."""
import hashlib, importlib.util, pathlib, re, struct, subprocess, sys, tempfile, zlib, os
def load(n, p):
    s = importlib.util.spec_from_file_location(n, p); m = importlib.util.module_from_spec(s); sys.modules[n] = m; s.loader.exec_module(m); return m
cd = load('addcd', '/mnt/e/DSH-Fuxi/ios27/fpdec-port/tools/add-cdhash.py'); rf = load('repack_fv', '/mnt/d/Codex/repack-fv.py')
base, outdir = map(pathlib.Path, sys.argv[1:3]); PRE = 'addons/NativeAdrenoMetal.bundle/'
raw = rf.read_file(str(base), 'base'); br = rf.parse_boot(raw, str(base)); st = rf.locate_payload(raw, br); d = bytearray(st.payload)
fo = next(m for m in range(0, min(len(d), 64 << 20), 2) if d[m+0x52:m+0x5a].startswith(b'FAT32') and d[m+0x1fe:m+0x200] == b'\x55\xaa')
fl = struct.unpack_from('<I', d, fo + 32)[0] * 512; env = dict(os.environ, MTOOLS_SKIP_CHECK='1'); P = '::/EFI/UniXNU/Payloads/kernel.macho.'
al = lambda x: (x + 7) & ~7
def entries(g):
    assert g[:8] == b'NGPUADD2' and struct.unpack_from('<Q', g, 16)[0] == len(g); o = 24; r = []
    for _ in range(struct.unpack_from('<I', g, 8)[0]):
        s = o; nl, mode, size, packed = struct.unpack_from('<IIQQ', g, o); o += 24; n = g[o:o+nl-1].decode(); o = al(o + nl); z = g[o:o+packed]; o = al(o + packed)
        r.append((n, mode, z, g[s:o]))
    assert o == len(g); return r
assert not outdir.exists(), 'OUTDIR exists'
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl])
    subprocess.run(['mcopy', '-n', '-i', str(fat), P + 'gpuaddon', str(td / 'gpuaddon')], check=True, env=env)
    for n, mode, z, _ in entries((td / 'gpuaddon').read_bytes()):
        if not n.startswith(PRE): continue
        rel = pathlib.PurePosixPath(n[len(PRE):]); assert '..' not in rel.parts and not rel.is_absolute()
        p = outdir / 'NativeAdrenoMetal.bundle' / rel; p.parent.mkdir(parents=True, exist_ok=True); b = zlib.decompress(z); p.write_bytes(b)
        print(n, len(b), cd.cdhash_of(p).hex() if b[:4] == b'\xcf\xfa\xed\xfe' else '')
