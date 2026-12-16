# Read-only (Claude 12-11): map VA 0x2bf75868c (cbz x8 gating Baseband Crash Recovery registration) to a DSC subcache file offset; check bytes. Text only.
import glob, os, subprocess, re
VA = 0x2bf75868c
out = subprocess.run(['ipsw','dsc','info',os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e')], capture_output=True, text=True).stdout
cur = None; hit = None
for line in out.splitlines():
    m = re.search(r'Cache \((\.\d+)\)', line)
    if m: cur = m.group(1); continue
    m = re.match(r'\s*(__\w+)\s*\|\s*\S+\s*\|\s*\S+\s*\|\s*0x[0-9a-f]+ \([^)]*\)\s*\|\s*(0x[0-9a-f]+)\s*\|\s*(0x[0-9a-f]+)', line)
    if m and cur:
        va = int(m.group(2), 16); fo = int(m.group(3), 16)
        seg_size = None
        sz = re.search(r'\|\s*0x([0-9a-f]+) \(', line)
        if sz and va <= VA < va + int(sz.group(1), 16):
            hit = (cur, va, fo, sz.group(1))
print('segment:', hit)
if hit:
    cur, va, fo, _ = hit
    off = fo + (VA - va)
    f = os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e' + cur)
    d = open(f, 'rb').read()
    print('file', os.path.basename(f), 'offset', hex(off), 'bytes', d[off:off+4].hex(), '(expect e80900b4 for cbz x8)')
