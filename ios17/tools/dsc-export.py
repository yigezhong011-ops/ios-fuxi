#!/usr/bin/env python3
"""dsc-export.py IMAGE_SUBSTR SYMTEXT [NINSN] : exported symbols of one image in the 21H16 dyld cache (export trie), and a
disassembly of those containing SYMTEXT. Pure python + llvm-mc."""
import glob, os, struct, subprocess, sys
D = '/root/fuxi/sysos-mnt/root/System/Library/Caches/com.apple.dyld'
sub, text = sys.argv[1], sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 80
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
    raise KeyError(hex(addr))
main = open(files[0], 'rb').read(0x400)
io, ic = struct.unpack_from('<II', main, 0x1c0)   # imagesOffset, imagesCount (new header)
with open(files[0], 'rb') as fh:
    fh.seek(io); imgs = fh.read(ic * 32); data = None
    for i in range(ic):
        addr, mt, ino, poff, pad = struct.unpack_from('<QQQII', imgs, i * 32)
        fh.seek(poff); path = fh.read(300).split(b'\0')[0].decode()
        if path.endswith('/' + sub) : base = addr; ipath = path; break
    else: sys.exit('image not found')
print(ipath, hex(base))
hdr = read(base, 0x8000); ncmds, = struct.unpack_from('<I', hdr, 16); off = 32; segs = {}; trie = None
for _ in range(ncmds):
    cmd, sz = struct.unpack_from('<II', hdr, off)
    if cmd == 0x19:
        name = hdr[off + 8:off + 24].split(b'\0')[0].decode(); va, vs, fo, fs = struct.unpack_from('<QQQQ', hdr, off + 24); segs[name] = (va, fo)
    if cmd == 0x80000033: trie = struct.unpack_from('<II', hdr, off + 8)
    if cmd in (0x22, 0x80000022): trie = struct.unpack_from('<II', hdr, off + 40)
    off += sz
le_va, le_fo = segs['__LINKEDIT']
t = read(le_va + trie[0] - le_fo, trie[1])
def uleb(b, i):
    r = s = 0
    while True:
        x = b[i]; i += 1; r |= (x & 0x7f) << s; s += 7
        if x < 0x80: return r, i
out = []
def walk(i, pre):
    ts, j = uleb(t, i)
    if ts:
        fl, k = uleb(t, j)
        if not fl & 8: v, k = uleb(t, k); out.append((pre, base + v))
    j += ts; nc = t[j]; j += 1
    for _ in range(nc):
        e = t.index(b'\0', j); s = t[j:e].decode(); j = e + 1; c, j = uleb(t, j); walk(c, pre + s)
walk(0, '')
for name, va in sorted(out, key=lambda x: x[1]):
    if text in name:
        print('== %s %#x' % (name, va))
        b = read(va, 4 * n)
        o = subprocess.run(['/usr/bin/llvm-mc', '--disassemble', '-triple=arm64e-apple-ios'], input=' '.join('0x%02x' % x for x in b), capture_output=True, text=True).stdout
        for k, l in enumerate([l.strip() for l in o.splitlines() if l.strip() and not l.strip().startswith('.')]):
            print('  %x: %s' % (va + 4 * k, l))
            if l.startswith(('ret', 'b\t', 'braa')) and k > 2: break
