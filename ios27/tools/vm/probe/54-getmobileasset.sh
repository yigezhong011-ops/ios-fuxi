#!/bin/bash
# Local read-only probe, round 54 (Claude 2026-12-10 night): BootModule::getMobileAsset_sync and its blocks — group
# enter/leave, log strings, MobileAsset calls and timeouts. Shows whether boot_sync waits on the asset answer. Text only.
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
def want(f):
    return ('BootModule::getMobileAsset_sync' in f or 'BootModule::registerForMobileAssetUpdates_sync' in f
            or 'BootModule::handleMobileAsset' in f or 'BootModule::lockMobileAsset' in f or 'MobileAssetUpdate' in f and 'BootModule' in f)
func = None; on = False; n = 0
for l in L:
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip(); on = want(func)
        if on: print(f'===== {func[:220]}')
        continue
    if on and re.search(r'; "|\bbl\s|\bb\s+[A-Za-z_]|dispatch_group|dispatch_after|dispatch_time|mov\s+w\d+, #0x[0-9a-f]{3,}', l):
        print('   ', l[:200]); n += 1
    if n > 500: break
PY
echo done
