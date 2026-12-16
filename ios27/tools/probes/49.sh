#!/bin/bash
# Local read-only probe, round 49 (Claude 2026-12-10 night): full disassembly of libBasebandManager (kept in the VM at
# /tmp/bm.txt), then: every call site of BootModule::changeState_sync with the enclosing function name and the
# log strings / immediates right before it. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
[ -s /tmp/bm.txt ] || ipsw dsc disass "$DSC" --image libBasebandManager.dylib --demangle 2>/dev/null | sed -E 's/^ *//' > /tmp/bm.txt
wc -l /tmp/bm.txt
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
func = None; start = 0
hits = []
for i, l in enumerate(L):
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip(); start = i
    if re.search(r'bl\s+BootModule::changeState_sync', l):
        hits.append((func, start, i))
print('call sites', len(hits))
for func, s, i in hits:
    print(f'===== in {func[:150]}')
    ctx = [x for x in L[max(s, i - 60):i + 1] if re.search(r'; "|bl\s|mov\s+w1, #|cmp|cb|tb|b\.', x)]
    for x in ctx[-16:]:
        print('   ', x[:190])
PY
echo "##### state name strings"
grep -oE '; "(Unknown|[A-Z][a-z]+(Off|On|ing|ed|Ready|Boot|Reset|Dead|Down|Up))"' /tmp/bm.txt | sort | uniq -c | sort -rn | head -30
echo done
