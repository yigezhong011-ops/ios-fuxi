#!/bin/bash
# Local read-only probe, round 51 (Claude 2026-12-10 night): any reference to 0x2bf738854 / BootModule::changeState in bm.txt,
# plus the boot-state log strings ("boot state changing", "Bootup request", "BootModule Started") with enclosing functions.
grep -nE '2bf738854|BootModule::changeState' /tmp/bm.txt | grep -v '^175568:' | head -20
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
func = None
pats = ['BootModule Started', 'Bootup request', 'boot state changing', 'Trying to boot', 'shouldBoot', 'Faking bootup',
        'Wait for Ready', 'transport is ready', 'Received bootup', 'bootup request', 'Boot request', 'PT requested']
for i, l in enumerate(L):
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip()
    for p in pats:
        if p in l and '; "' in l:
            print(f'{p!r:28} in {func[:120]}  @ {l[:12]}')
PY
echo done
