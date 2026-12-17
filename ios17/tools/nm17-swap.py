#!/usr/bin/env python3
"""nm17-swap.py BASE.img BUNDLE_DIR OUT.img [--args-add "..."]: iOS 17 image (gzip payload) with another NativeAdrenoMetal.bundle.
The whole bundle is replaced (the old one had libvulkan_freedreno.dylib and gpu-build.json), and the CDHashes of its Mach-O
files go into the owner trust module. Everything else is byte-identical; the result is read back and compared."""
import hashlib, importlib.util, pathlib, re, struct, subprocess, sys, tempfile, zlib, os
import os as _o, sys as _s
def _real_gpu(path):  # 2026-12-17: nm17k shipped the mock GPU backend (black screen, fence 0, false 115 fps)
    d = open(path, 'rb').read()
    if b'IoKitAdrenoTransport' not in d or b'IOConnectMapMemory64' not in d:
        _s.exit('REFUSED: driver has no IoKitAdrenoTransport (mock GPU backend): ' + path)
for _a in _s.argv[1:]:
    if _o.path.isdir(_a) and _o.path.exists(_o.path.join(_a, 'NativeAdrenoMetal')): _real_gpu(_o.path.join(_a, 'NativeAdrenoMetal'))
def load(n, p):
    s = importlib.util.spec_from_file_location(n, p); m = importlib.util.module_from_spec(s); sys.modules[n] = m; s.loader.exec_module(m); return m
cd = load('addcd', '/mnt/e/DSH-Fuxi/ios27/fpdec-port/tools/add-cdhash.py'); rf = load('repack_fv', '/mnt/d/Codex/repack-fv.py')
base, bundle, out = map(pathlib.Path, sys.argv[1:4]); PRE = 'addons/NativeAdrenoMetal.bundle/'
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
def pack(n, mode, b):
    z = zlib.compress(b, 9); e = struct.pack('<IIQQ', len(n) + 1, mode, len(b), len(z)) + n.encode() + b'\0'; e += b'\0' * (al(len(e)) - len(e)) + z; return e + b'\0' * (al(len(e)) - len(e))
with tempfile.TemporaryDirectory(dir='/root/fuxi') as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(d[fo:fo+fl])
    for n in ('gpuaddon', 'trustcache'): subprocess.run(['mcopy', '-n', '-i', str(fat), P + n, str(td / n)], check=True, env=env)
    old = entries((td / 'gpuaddon').read_bytes()); modes = {n: m for n, m, _, _ in old}
    new = []
    files = sorted(p for p in bundle.rglob('*') if p.is_file())
    for p in files:
        n = PRE + str(p.relative_to(bundle)); b = p.read_bytes(); mode = modes.get(n, 0o755 if b[:4] == b'\xcf\xfa\xed\xfe' else 0o644); new.append(pack(n, mode, b)); print('+', n, oct(mode), len(b))
    keep = [(n, blob) for n, _, _, blob in old if not n.startswith(PRE)]
    for n, *_ in old:
        if n.startswith(PRE): print('-', n)
    body = b''.join(new) + b''.join(b for _, b in keep); g = b'NGPUADD2' + struct.pack('<IIQ', len(new) + len(keep), 0, 24 + len(body)) + body
    entries(g); assert len(g) < 64 << 20; (td / 'gpuaddon').write_bytes(g)
    mods = cd.parse_bundle((td / 'trustcache').read_bytes()); parsed = [cd.parse_module(m) for m in mods]
    oldbin = next(zlib.decompress(z) for n, _, z, _ in old if n == PRE + 'NativeAdrenoMetal'); (td / 'oldbin').write_bytes(oldbin); oh = cd.cdhash_of(td / 'oldbin')
    k = [i for i, (_, es) in enumerate(parsed) if any(e[:20] == oh for e in es)]; assert len(k) == 1, ('old plugin hash in modules', k); k = k[0]
    uuid, owner = parsed[k]; flags = next(e[20:] for e in owner if e[:20] == oh); print('owner module', k, len(owner), 'entries, flags', flags.hex())
    hs = [cd.cdhash_of(p) for p in files if p.read_bytes()[:4] == b'\xcf\xfa\xed\xfe']
    for h in hs: print('cdhash', h.hex(), 'already trusted' if any(e[:20] == h for e in owner) else 'added')
    mods[k] = cd.build_module(uuid, [e for e in owner if e[:20] not in hs] + [h + flags for h in hs])
    starts = []; c = 4 + 4 * len(mods)
    for m in mods: starts.append(c); c += len(m)
    t = struct.pack(f'<{1 + len(mods)}I', len(mods), *starts) + b''.join(mods); assert cd.valid_like_loader(t); (td / 'trustcache').write_bytes(t)
    for n in ('gpuaddon', 'trustcache'): subprocess.run(['mcopy', '-i', str(fat), '-o', str(td / n), P + n], check=True, env=env)
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL)
    nf = fat.read_bytes(); assert len(nf) == fl; nd = bytes(d[:fo]) + nf + bytes(d[fo+fl:])
    o2, ks = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail); out.write_bytes(o2); rf.verify_written(str(out), nd)
    print('WROTE', out, len(o2), 'sha', hashlib.sha256(o2).hexdigest()[:8], 'gpuaddon', len(g))
