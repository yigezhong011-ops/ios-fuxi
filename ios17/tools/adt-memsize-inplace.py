#!/usr/bin/env python3
"""adt-memsize-inplace.py BASE OUT SIZE : change the ADT darwinboot-memory-size (u64, the window DarwinBoot hands XNU) in the
boot payload, same length; repack via repack-fv.py and verify (same flow as adt-subtype-inplace.py).
fuxi UEFI MemoryMapLib: DRAM 0x8C0000000+3 GiB and 0x980000000+6 GiB are adjacent = 9 GiB contiguous conventional RAM; the
window starts at 0x8C0004000. The native 4K bootstrap pool (16 pages) maps up to 6 GiB; above that needs UniXNU #249 (22 pages).
board.toml default 0x130000000 (4.75 GiB). SIZE must be 2 MiB aligned."""
import importlib.util, struct, sys
spec = importlib.util.spec_from_file_location("repack_fv", "/mnt/d/Codex/repack-fv.py")
rf = importlib.util.module_from_spec(spec); sys.modules["repack_fv"] = rf; spec.loader.exec_module(rf)
base, out, new = sys.argv[1], sys.argv[2], int(sys.argv[3], 0)
# The author DarwinBoot (WindowSize.h) rejects anything above 0x200000000 (8 GiB). Above that the image must first get
# fd-darwinboot-9g.py (cap 0x240000000); the window from 0x8C0004000 must also end inside DRAM (0xB00000000), so the
# largest 2 MiB-aligned window is 0x23FE00000. Pass --db9 to confirm the loader is patched.
db9 = '--db9' in sys.argv
assert new % 0x200000 == 0 and 0x10000000 <= new <= (0x23FE00000 if db9 else 0x200000000), \
    (hex(new), 'above 8 GiB needs fd-darwinboot-9g.py first and --db9')
raw = rf.read_file(base, 'base'); br = rf.parse_boot(raw, base); st = rf.locate_payload(raw, br)
d = bytearray(st.payload)
name = b'darwinboot-memory-size'.ljust(32, b'\0')
hits = []; i = d.find(name)
while i >= 0:
    hits.append(i); i = d.find(name, i + 1)
print('darwinboot-memory-size props found', len(hits))
assert hits, 'no darwinboot-memory-size in payload'
for h in hits:
    ln, = struct.unpack_from('<I', d, h + 32); assert ln & 0x7fffffff == 8, ('len', ln)
    old, = struct.unpack_from('<Q', d, h + 36)
    struct.pack_into('<Q', d, h + 36, new)
    print('  at payload+0x%x: %#x -> %#x' % (h, old, new))
nd = bytes(d)
out_raw, ks = rf.build_image(br, raw, rf.deflate_payload(nd, 6), st.tail)
open(out, 'wb').write(out_raw); rf.verify_written(out, nd); print('VERIFIED OK', out)
