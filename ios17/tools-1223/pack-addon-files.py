#!/usr/bin/env python3
"""pack-addon-files.py 源.img 目标.img 名字=本地文件[@模式] …：替换或新增插件包里的文件，Mach-O 自动登记信任；内核和参数不动。"""
import pathlib, sys
src = pathlib.Path('/mnt/e/DSH-Fuxi/dump/wsl/pack-mall3a-aid.py').read_text()
head = src.split("    old = entries((td / 'gpuaddon').read_bytes())")[0]; tail = src.split("    fat.write_bytes(fat_bytes)\n")[1]
base, out = sys.argv[1:3]; assert not pathlib.Path(out).exists(), '目标已存在'
FILES = {}
for x in sys.argv[3:]:
    n, p = x.split('=', 1); p, _, m = p.partition('@'); FILES[n] = (pathlib.Path(p), int(m, 8) if m else None)
first = next(iter(FILES.values()))[0]
mid = '''    old = entries((td / 'gpuaddon').read_bytes()); blobs = []; seen = set()
    for n, mode, z, b in old:
        if n in FILES:
            p, m = FILES[n]; seen.add(n); blobs.append(pack_entry(n, m or mode, p.read_bytes())); print('换', n)
        else: blobs.append(b)
    for n, (p, m) in FILES.items():
        if n not in seen: assert m, n + ' 是新文件，要写模式'; blobs.append(pack_entry(n, m, p.read_bytes())); print('加', n)
    body = b''.join(blobs); g = b'NGPUADD2' + struct.pack('<IIQ', len(blobs), 0, 24 + len(body)) + body
    entries(g); assert len(g) < 64 << 20; (td / 'gpuaddon').write_bytes(g)
    mods = cd.parse_bundle((td / 'trustcache').read_bytes()); parsed = [cd.parse_module(m) for m in mods]
    (td / 'oldbin').write_bytes(zlib.decompress(next(z for n, _, z, _ in old if n == 'addons/NativeAdrenoMetal.bundle/NativeAdrenoMetal')))
    oh = cd.cdhash_of(td / 'oldbin'); k = [i for i, (_, es) in enumerate(parsed) if any(e[:20] == oh for e in es)]; assert len(k) == 1, k
    k = k[0]; uuid, owner = parsed[k]; flags = next(e[20:] for e in owner if e[:20] == oh)
    hs = [cd.cdhash_of(p) for p, _ in FILES.values() if p.read_bytes()[:4] == b'\\xcf\\xfa\\xed\\xfe']; print('信任', [h.hex()[:8] for h in hs])
    mods[k] = cd.build_module(uuid, [e for e in owner if e[:20] not in hs] + [h + flags for h in hs])
    starts = []; c = 4 + 4 * len(mods)
    for m in mods: starts.append(c); c += len(m)
    t = struct.pack(f'<{1 + len(mods)}I', len(mods), *starts) + b''.join(mods); assert cd.valid_like_loader(t); (td / 'trustcache').write_bytes(t)
    for n in ('gpuaddon', 'trustcache'): subprocess.run(['mcopy', '-i', str(fat), '-o', str(td / n), P + n], check=True, env=env)
'''
sys.argv = ['x', base, str(first), out]; exec(compile(head.replace("assert dylib_bytes[:4] == b'\\xcf\\xfa\\xed\\xfe', 'not a 64-bit Mach-O dylib'", 'pass') + mid + tail, 'pack', 'exec'))
