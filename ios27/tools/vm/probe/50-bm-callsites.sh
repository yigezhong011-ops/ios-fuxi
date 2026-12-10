#!/bin/bash
# Local read-only probe, round 50 (Claude 2026-12-10 night): in /tmp/bm.txt (round 49), find how changeState_sync is
# referenced (bl to its address 0x2bf738854, or b), print enclosing function + context. Text only.
grep -nE '(bl|b)\s+(0x2bf738854|BootModule::changeState_sync|_*ZN10BootModule16changeState)' /tmp/bm.txt | head -20
grep -nE 'changeState_sync' /tmp/bm.txt | head -10
python3 - <<'PY'
import re
L = open('/tmp/bm.txt').read().splitlines()
func = None; start = 0; hits = []
for i, l in enumerate(L):
    if l and not l.startswith('0x') and not l.startswith(';'):
        func = l.strip(); start = i
    if re.search(r'\bbl?\s+(0x2bf738854|BootModule::changeState_sync)', l):
        hits.append((func, start, i))
print('call sites', len(hits))
for func, s, i in hits:
    print(f'===== in {func[:150]}')
    ctx = [x for x in L[max(s, i - 70):i + 1] if re.search(r'; "|\bbl\s|mov\s+w1, #|cmp|cbn?z|tbn?z|b\.', x)]
    for x in ctx[-14:]:
        print('   ', x[:190])
PY
echo done
