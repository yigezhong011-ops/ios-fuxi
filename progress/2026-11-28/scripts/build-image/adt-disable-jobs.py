#!/usr/bin/env python3
"""adt-disable-jobs.py IN OUT [CSV_LABELS] : set /chosen/sheng-disable-jobs in an existing ADT
(read by BootWatchdogPolicy.c patched with fuxi-adt-disable-jobs.py; 0 boot-args bytes).
Default list disables the 7 verified 21H16 boot-storm daemons while keeping bluetoothd & CommCenter.
Supports IN == OUT (in-place update). Gemini 2026-11-28."""
import struct
import sys

DEFAULT_JOBS = (
    'com.apple.locationd,'
    'com.apple.identityservicesd,'
    'com.apple.gamed,'
    'com.apple.passd,'
    'com.apple.liveactivitiesd,'
    'com.apple.watchlistd,'
    'com.apple.privacyaccountingd'
)


def parse(b, o):
    np, nc = struct.unpack_from('<II', b, o)
    o += 8
    props = []
    for _ in range(np):
        k, ln = struct.unpack_from('<32sI', b, o)
        o += 36
        n = ln & 0x7fffffff
        props.append([k.rstrip(b'\0').decode(), b[o:o + n], ln & 0x80000000])
        o += n + (-n % 4)
    kids = []
    for _ in range(nc):
        c, o = parse(b, o)
        kids.append(c)
    return [props, kids], o


def ser(nd):
    props, kids = nd
    r = struct.pack('<II', len(props), len(kids))
    for k, d, fl in props:
        r += struct.pack('<32sI', k.encode(), len(d) | fl) + d + bytes(-len(d) % 4)
    return r + b''.join(ser(c) for c in kids)


def get(nd, key):
    for p in nd[0]:
        if p[0] == key:
            return p
    return None


def name(nd):
    p = get(nd, 'name')
    return p[1].rstrip(b'\0').decode() if p else ''


def setp(nd, key, val):
    p = get(nd, key)
    if p:
        p[1] = val
        p[2] = 0
    else:
        nd[0].append([key, val, 0])


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(f'usage: {sys.argv[0]} IN.adt OUT.adt [label1,label2,...]')
    in_path, out_path = sys.argv[1], sys.argv[2]
    jobs = sys.argv[3] if len(sys.argv) == 4 else DEFAULT_JOBS
    assert len(jobs) < 1024, f'jobs too long ({len(jobs)} >= 1024)'
    b = open(in_path, 'rb').read()
    root, end = parse(b, 0)
    assert end == len(b) or not b[end:].strip(b'\0'), ('trailing bytes', end, len(b))
    assert ser(root) == b[:end], 'round trip failed'

    chosen = next((c for c in root[1] if name(c) == 'chosen'), None)
    assert chosen is not None, 'no /chosen node in ADT'

    before = get(chosen, 'sheng-disable-jobs')
    print('/chosen/sheng-disable-jobs before:', before[1].rstrip(b'\0').decode() if before else None)
    setp(chosen, 'sheng-disable-jobs', jobs.encode('ascii') + b'\0')
    out = ser(root)
    open(out_path, 'wb').write(out)

    r2, end2 = parse(out, 0)
    assert end2 == len(out), ('output parse mismatch', end2, len(out))
    c2 = next(c for c in r2[1] if name(c) == 'chosen')
    after = get(c2, 'sheng-disable-jobs')[1].rstrip(b'\0').decode()
    print(f'/chosen/sheng-disable-jobs after ({len(after)} B, {len(after.split(","))} jobs): {after}')
    print(f'written {len(b)} -> {len(out)} bytes')


if __name__ == '__main__':
    main()
