#!/bin/bash
# Local read-only probe, round 55 (Claude 2026-12-10 night): only BootModule::getMobileAsset_sync and the blocks inside it.
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
func = None; on = False; n = 0
for l in L:
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip()
        on = ('getMobileAsset_sync' in func) and ('registerFor' not in func)
        if on: print(f'===== {func[:200]}')
        continue
    if on and re.search(r'; "|\bbl\s|\bb\s+[A-Za-z_]|blraa', l):
        print('   ', l[:200]); n += 1
        if n > 260: break
PY
echo done
