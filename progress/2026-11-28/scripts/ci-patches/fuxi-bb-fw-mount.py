#!/usr/bin/env python3
"""Gemini 2026-11-28: fuxi-bb-fw-mount.py ROOT... : port ONLY the baseband firmware union-mounts from
Kerfand 2a1c720 zz-xpc-manifest-mount.patch into XNU bsd/kern/kern_exec.c (skipping /System/Library/xpc).
Mounts:
  1. /private/var/ngpu/owner-apps/firmware -> /usr/standalone/firmware
  2. /private/var/ngpu/p -> /private/preboot (placeholder dir)
  3. /private/var/ngpu/owner-apps/firmware/Baseband/Mav16 -> /private/preboot/<hash>/usr/local/standalone/firmware/Baseband/Mav16
     (reuses the single Mav16 bundle copy; avoids doubling addon size).
Anchors after 'fuxi sideload apps mount' if present, else after 'fuxi btd mount'.
Usage: fuxi-bb-fw-mount.py ROOT..."""
import pathlib
import sys

ANCHORS = (
    '\tprintf("fuxi sideload apps mount: stage %d status %d\\n", apps_stage, apps_status);\n',
    '\tprintf("fuxi btd mount: stage %d status %d\\n", btd_stage, btd_status);\n',
)

SNIPPET = '''\t/* fuxi baseband firmware mounts (Kerfand 2a1c720 zz-xpc-manifest-mount.patch, firmware/preboot parts only):
\t * 1) BootControllerLegacy::prepare reads /usr/standalone/firmware/Baseband/Mav16/Info.plist
\t * 2) capabilities::radio::personalizedFirmwarePath() stats /private/preboot/<boot-manifest-hash>/usr/local/standalone/firmware/Baseband/Mav16
\t * 3) Mount the single Mav16 bundle over the preboot placeholder so only one copy is needed. */
\tstatic volatile int fw_stage = 0, fw_status = -1;
\tstatic const char fw_source[] = "/private/var/ngpu/owner-apps/firmware", fw_point[] = "/usr/standalone/firmware";
\tnative_gpu_addon_mount(p, scratch, 0xe00, fw_source, sizeof(fw_source), fw_point, sizeof(fw_point),
\t    "/usr/standalone/firmware", "/usr/standalone/firmware/Baseband/Mav16/Info.plist", &fw_stage, &fw_status);
\tprintf("fuxi baseband firmware mount: stage %d status %d\\n", fw_stage, fw_status);
\tstatic volatile int pb_stage = 0, pb_status = -1;
\tstatic const char pb_source[] = "/private/var/ngpu/p", pb_point[] = "/private/preboot";
\tnative_gpu_addon_mount(p, scratch, 0xe00, pb_source, sizeof(pb_source), pb_point, sizeof(pb_point),
\t    "/private/preboot", "/private/preboot/1FBB9ACDD5C306ED7FA7867D859167CAAF78E7F7834A6845CFFC32D023AB5194D6AB82271C70B2822499F6A7B9C31276/usr/local/standalone/firmware/Baseband/Mav16/.fuxi-mount", &pb_stage, &pb_status);
\tprintf("fuxi preboot firmware mount: stage %d status %d\\n", pb_stage, pb_status);
\tstatic volatile int pf_stage = 0, pf_status = -1;
\tstatic const char pf_source[] = "/private/var/ngpu/owner-apps/firmware/Baseband/Mav16",
\t    pf_point[] = "/private/preboot/1FBB9ACDD5C306ED7FA7867D859167CAAF78E7F7834A6845CFFC32D023AB5194D6AB82271C70B2822499F6A7B9C31276/usr/local/standalone/firmware/Baseband/Mav16";
\tnative_gpu_addon_mount(p, scratch, 0xe00, pf_source, sizeof(pf_source), pf_point, sizeof(pf_point),
\t    pf_point, "/private/preboot/1FBB9ACDD5C306ED7FA7867D859167CAAF78E7F7834A6845CFFC32D023AB5194D6AB82271C70B2822499F6A7B9C31276/usr/local/standalone/firmware/Baseband/Mav16/Info.plist", &pf_stage, &pf_status);
\tprintf("fuxi preboot firmware bundle mount: stage %d status %d\\n", pf_stage, pf_status);
'''

n = 0
for root in sys.argv[1:]:
    for p in sorted(pathlib.Path(root).rglob('bsd/kern/kern_exec.c')):
        s = p.read_text()
        if 'fuxi preboot firmware bundle mount' in s:
            print('bb-fw-mount: already', p)
            n += 1
            continue
        anchor = next((a for a in ANCHORS if a in s), None)
        assert anchor is not None, f'{p}: neither sideload nor btd mount anchor found'
        assert s.count(anchor) == 1, f'{p}: anchor count={s.count(anchor)}'
        p.write_text(s.replace(anchor, anchor + SNIPPET, 1))
        n += 1
        print('bb-fw-mount:', p, 'after', anchor.strip()[:36])
assert n >= 1, 'no bsd/kern/kern_exec.c patched'
