#!/bin/bash
# Local read-only probe, round 52 (Claude 2026-12-10 night): BootModule::boot_sync body (filtered) and every function that
# references boot_sync (direct bl or address taken for a block). Text only.
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
func = None; inb = False
print('##### boot_sync body')
n = 0
for i, l in enumerate(L):
    if l and not l.startswith('0x') and not l.startswith(';'):
        inb = l.startswith('BootModule::boot_sync()')
        func = l.strip()
        continue
    if inb and re.search(r'; "|\bbl\s|blraa|cmp|cbn?z|tbn?z|b\.|ret', l):
        print('   ', l[:200]); n += 1
        if n > 140: break
print('##### references to boot_sync')
func = None
for i, l in enumerate(L):
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip(); continue
    if 'boot_sync' in l and not (func or '').startswith('BootModule::boot_sync()'):
        print(f'   in {func[:140]}: {l[:160]}')
PY
echo done
