#!/bin/bash
# Local read-only probe, round 53 (Claude 2026-12-10 night): BootModule::start and its $_0 lambdas — log strings, calls and
# group enter/leave/notify, to see which start task must finish before boot_sync runs. Text only.
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
want = lambda f: f.startswith('BootModule::start(') or 'in BootModule::start(' in f or 'BootModule::start(dispatch::group_session)::$_0' in f
func = None; on = False; n = 0
for l in L:
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip(); on = want(func)
        if on: print(f'===== {func[:200]}')
        continue
    if on and re.search(r'; "|\bbl\s|\bb\s+[A-Za-z_]|blraa|dispatch_group|ret', l):
        print('   ', l[:200]); n += 1
    if n > 400: break
PY
echo done
