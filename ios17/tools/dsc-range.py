#!/usr/bin/env python3
"""dsc-range.py ADDR_HEX NINSN : disassemble N instructions at a cache address; annotate bl targets that are
objc_msgSend$sel stubs (via dsc-stubsel) or branch islands (adrp x16; add x16; br x16) with the target's symbol."""
import glob, os, struct, subprocess, sys, re
D = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
W = '/mnt/e/DSH-Fuxi/dump/wsl'
files = [p for p in sorted(glob.glob(os.path.join(D, 'dyld_shared_cache_arm64e*'))) if not p.endswith(('.symbols', '.map', '.atlas'))]
maps = []
for p in files:
    with open(p, 'rb') as fh:
        h = fh.read(0x200); mo, mc = struct.unpack_from('<II', h, 0x10); fh.seek(mo); mm = fh.read(mc * 32)
        for i in range(mc):
            a, sz, fo = struct.unpack_from('<QQQ', mm, i * 32); maps.append((a, sz, fo, p))
def read(addr, size):
    for a, sz, fo, p in maps:
        if a <= addr < a + sz:
            with open(p, 'rb') as fh: fh.seek(fo + addr - a); return fh.read(size)
def adrp(i, pc):
    imm = ((i >> 29) & 3) | (((i >> 5) & 0x7ffff) << 2)
    if imm & (1 << 20): imm -= 1 << 21
    return (pc & ~0xfff) + (imm << 12)
cache = {}
def name(t):
    if t in cache: return cache[t]
    w = struct.unpack('<3I', read(t, 12)); r = ''
    if (w[0] & 0x9f00001f) == 0x90000010 and (w[1] & 0xffc003ff) == 0x91000210 and w[2] == 0xd61f0200:
        tgt = adrp(w[0], t) + ((w[1] >> 10) & 0xfff)
        o = subprocess.run(['python3', '-I', W + '/dsc-addr.py', D, '%x' % tgt], capture_output=True, text=True).stdout.splitlines()
        r = 'island->' + (o[-1] if o else hex(tgt))
    else:
        o = subprocess.run(['python3', '-I', W + '/dsc-stubsel.py', '%x' % t], capture_output=True, text=True).stdout.strip()
        if 'not a selector' not in o and o: r = 'msgSend ' + o.split(' ', 1)[1]
        else:
            o = subprocess.run(['python3', '-I', W + '/dsc-addr.py', D, '%x' % t], capture_output=True, text=True).stdout.splitlines()
            r = o[-1] if o else ''
    cache[t] = r; return r
pc = int(sys.argv[1], 16); n = int(sys.argv[2])
b = read(pc, 4 * n)
out = subprocess.run(['/usr/bin/llvm-mc', '--disassemble', '-triple=arm64e-apple-ios'], input=' '.join('0x%02x' % x for x in b), capture_output=True, text=True).stdout
lines = [l.strip() for l in out.splitlines() if l.strip() and not l.strip().startswith('.')]
for k, l in enumerate(lines):
    a = pc + 4 * k; note = ''
    m = re.match(r'(bl|b)\s+#(-?0x[0-9a-f]+|-?\d+)', l)
    if m:
        off = int(m.group(2), 0); t = a + off; note = '  ; %x %s' % (t, name(t) if m.group(1) == 'bl' else '')
    print('%x: %s%s' % (a, l, note))
