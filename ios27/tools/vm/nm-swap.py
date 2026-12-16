#!/usr/bin/env python3
"""nm-swap.py BASE.img BUNDLE_DIR OUT.img : put another NativeAdrenoMetal.bundle into a built image (Claude 12-16).

Same idea as Kerfand's ports/fuxi-ios27/pack-fox.sh: replace the bundle's files in the gpuaddon (NGPUADD2) and add the
new binary's CDHash to the owner trust module, so a driver-only change needs no full build. Nothing else changes.
"""
import importlib.util, pathlib, struct, subprocess, sys, tempfile, zlib
spec = importlib.util.spec_from_file_location('addcd', '/mnt/e/DSH-Fuxi/ios27/fpdec-port/tools/add-cdhash.py')
cd = importlib.util.module_from_spec(spec); spec.loader.exec_module(cd)
base, bundle, out = map(pathlib.Path, sys.argv[1:4])
PRE = 'addons/NativeAdrenoMetal.bundle/'
data = base.read_bytes()
i = data.find(b'FUXIESP    FAT32'); assert i > 0
fo = i - 0x47; fl = struct.unpack_from('<I', data, fo + 32)[0] * 512
with tempfile.TemporaryDirectory() as td:
    td = pathlib.Path(td); fat = td / 'fat.img'; fat.write_bytes(data[fo:fo + fl])
    P = '::/EFI/UniXNU/Payloads/kernel.macho.'
    for n in ('gpuaddon', 'trustcache'):
        subprocess.run(['mcopy', '-n', '-i', str(fat), '-o', P + n, str(td / n)], check=True)
    g = (td / 'gpuaddon').read_bytes()
    magic, cnt, flags, tot = struct.unpack_from('<8sIIQ', g, 0); assert magic == b'NGPUADD2' and tot == len(g)
    al = lambda x: (x + 7) & ~7
    res = bytearray(g[:24]); o = 24; done = set()
    for _ in range(cnt):
        st = o; nl, mode, size, packed = struct.unpack_from('<IIQQ', g, o); o += 24
        name = g[o:o + nl - 1].decode(); o = al(o + nl); o = al(o + packed)
        f = bundle / name[len(PRE):] if name.startswith(PRE) else None
        if f is None:
            res += g[st:o]; continue
        assert f.is_file(), f'{name}: not in the new bundle (base image without NativeMetal?)'
        raw = f.read_bytes(); z = zlib.compress(raw, 9)
        e = struct.pack('<IIQQ', nl, mode, len(raw), len(z)) + name.encode() + b'\0'
        e += b'\0' * (al(len(e)) - len(e)) + z; e += b'\0' * (al(len(e)) - len(e)); res += e; done.add(name[len(PRE):])
        print(f'{name}: {size} -> {len(raw)} B')
    want = {str(p.relative_to(bundle)) for p in bundle.rglob('*') if p.is_file()}
    assert done == want, (done, want)
    struct.pack_into('<8sIIQ', res, 0, magic, cnt, flags, len(res)); assert len(res) < 64 << 20, len(res)
    (td / 'gpuaddon').write_bytes(res)
    mods = cd.parse_bundle((td / 'trustcache').read_bytes()); uuid, owner = cd.parse_module(mods[0])
    h = cd.cdhash_of(bundle / 'NativeAdrenoMetal'); print('cdhash', h.hex())
    mods[0] = cd.build_module(uuid, [x for x in owner if x[:20] != h] + [h + bytes([2, 0, 0, 0])])
    starts = []; c = 4 + 4 * len(mods)
    for m in mods: starts.append(c); c += len(m)
    t = struct.pack(f'<{1 + len(mods)}I', 3, *starts) + b''.join(mods); assert cd.valid_like_loader(t)
    (td / 'trustcache').write_bytes(t)
    for n in ('gpuaddon', 'trustcache'):
        subprocess.run(['mcopy', '-i', str(fat), '-o', str(td / n), P + n], check=True)
    subprocess.run(['fsck.vfat', '-n', str(fat)], check=True, stdout=subprocess.DEVNULL)
    d = bytearray(data); d[fo:fo + fl] = fat.read_bytes()
    out.parent.mkdir(parents=True, exist_ok=True); out.write_bytes(d); print('WROTE', out, len(res), 'B gpuaddon')
