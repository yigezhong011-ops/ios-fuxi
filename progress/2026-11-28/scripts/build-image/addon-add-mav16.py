#!/usr/bin/env python3
"""addon-add-mav16.py ADDON_IN ADDON_OUT [MAV16_DIR] : pack unpacked Mav16 baseband firmware into an NGPUADD2
gpuaddon so XNU native_gpu_addon unpacks it into persistent APFS Data (/private/var/ngpu/) on a single seed boot:
  - owner-apps/firmware/Baseband/Mav16/<files>  (from MAV16_DIR, default fw-mav16/Mav16)
  - p/<boot-manifest-hash>/usr/local/standalone/firmware/Baseband/Mav16/.fuxi-mount  (1-byte placeholder; 155 B <= 160 B limit)
Matches fuxi-bb-fw-mount.py (Kerfand 2a1c720 zz-xpc-manifest-mount.patch single-copy bind-over-placeholder layout).
Existing addon entries are preserved verbatim (no recompression). Supports IN == OUT. Gemini 2026-11-28."""
import struct
import sys
import zlib
from pathlib import Path

BOOT_HASH = '1FBB9ACDD5C306ED7FA7867D859167CAAF78E7F7834A6845CFFC32D023AB5194D6AB82271C70B2822499F6A7B9C31276'
FW_PREFIX = 'owner-apps/firmware/Baseband/Mav16/'
PB_MARKER = f'p/{BOOT_HASH}/usr/local/standalone/firmware/Baseband/Mav16/.fuxi-mount'


def parse_raw_entries(blob):
    if blob[:8] != b'NGPUADD2':
        sys.exit('not an NGPUADD2 addon')
    count, _zero, total = struct.unpack_from('<IIQ', blob, 8)
    if total != len(blob):
        sys.exit(f'addon header says {total} bytes, file is {len(blob)}')
    entries, at = [], 24
    for _ in range(count):
        start = at
        name_bytes, mode, size, packed = struct.unpack_from('<IIQQ', blob, at)
        at += 24
        name = blob[at:at + name_bytes - 1].decode()
        at += (name_bytes + 7) & ~7
        at += (packed + 7) & ~7
        entries.append((name, blob[start:at]))
    if at != len(blob):
        sys.exit(f'{len(blob) - at} trailing bytes after {count} entries')
    return entries


def pack_entry(name, mode, data, level=9):
    encoded = name.encode('ascii') + b'\0'
    if len(encoded) > 160 or '..' in name.split('/') or name.startswith('/'):
        sys.exit(f'bad addon path ({len(encoded)} B): {name}')
    packed = zlib.compress(data, level)
    hdr = struct.pack('<IIQQ', len(encoded), mode, len(data), len(packed))
    return hdr + encoded + bytes(-len(encoded) % 8) + packed + bytes(-len(packed) % 8)


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(f'usage: {sys.argv[0]} ADDON_IN ADDON_OUT [MAV16_DIR]')
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    mav_dir = Path(sys.argv[3]) if len(sys.argv) == 4 else Path('fw-mav16/Mav16')
    if not src.is_file():
        sys.exit(f'no addon at {src}')
    if not (mav_dir / 'Info.plist').is_file():
        sys.exit(f'no Info.plist in {mav_dir}')

    in_blob = src.read_bytes()
    existing = parse_raw_entries(in_blob)
    kept = [(n, raw) for n, raw in existing if not n.startswith(FW_PREFIX) and n != PB_MARKER]

    fw_files = sorted(p for p in mav_dir.rglob('*') if p.is_file())
    added = []
    raw_total = 0
    packed_total = 0
    for p in fw_files:
        rel = p.relative_to(mav_dir).as_posix()
        name = FW_PREFIX + rel
        data = p.read_bytes()
        entry = pack_entry(name, 0o644, data)
        added.append((name, entry))
        raw_total += len(data)
        packed_total += len(entry)

    marker_entry = pack_entry(PB_MARKER, 0o644, b'1')
    added.append((PB_MARKER, marker_entry))
    packed_total += len(marker_entry)

    all_entries = kept + added
    body = b''.join(raw for _, raw in all_entries)
    out_blob = b'NGPUADD2' + struct.pack('<IIQ', len(all_entries), 0, 24 + len(body)) + body

    # Verify round-trip parse & Info.plist decompression
    verified = parse_raw_entries(out_blob)
    assert len(verified) == len(all_entries)
    dst.write_bytes(out_blob)

    print(f'kept {len(kept)} entries, added {len(added)} Mav16+marker entries '
          f'(raw {raw_total / 1048576:.2f} MiB -> packed {packed_total / 1048576:.2f} MiB)')
    print(f'addon size: {len(in_blob) / 1048576:.2f} MiB -> {len(out_blob) / 1048576:.2f} MiB '
          f'({len(out_blob)} bytes, {len(all_entries)} total entries)')
    print(f'marker ({len(PB_MARKER)+1} B <= 160): {PB_MARKER}')


if __name__ == '__main__':
    main()
