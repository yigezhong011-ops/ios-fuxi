#!/usr/bin/env python3
"""Copy the arm64e dyld shared cache files out of the 21H16 SystemOS cryptex image (raw APFS) with pyfsapfs.
Usage: dsc-extract.py SYSTEMOS_IMG OUTDIR"""
import os, sys, pyfsapfs
img, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
c = pyfsapfs.container(); c.open(img)
print('volumes', c.number_of_volumes)
v = c.get_volume(0); print('volume', v.name)
def walk(e, path, depth=0):
    for i in range(e.number_of_sub_file_entries):
        s = e.get_sub_file_entry(i); p = path + '/' + s.name
        if 'dyld' in p and depth <= 6:
            if s.number_of_sub_file_entries:
                walk(s, p, depth + 1)
            elif s.name.startswith('dyld_shared_cache_arm64e') and not s.name.endswith(('.map', '.atlas')):
                dst = os.path.join(out, s.name); n = s.size
                with open(dst, 'wb') as f:
                    off = 0
                    while off < n:
                        b = s.read_buffer(min(64 << 20, n - off)); f.write(b); off += len(b)
                print('copied', p, n)
        elif depth < 4 and s.number_of_sub_file_entries and s.name in ('System', 'Library', 'Caches', 'com.apple.dyld', 'OS', 'private', 'preboot'):
            walk(s, p, depth + 1)
root = v.get_file_entry_by_path('/') or v.get_file_entry_by_identifier(2)
print('root', root)
print('root entries', root.number_of_sub_file_entries, [root.get_sub_file_entry(i).name for i in range(root.number_of_sub_file_entries)])
walk(root, '')
