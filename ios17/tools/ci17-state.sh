#!/bin/bash
# ci17-state.sh [RUN_ID] : runs of yigezhong011-ops/unixnu-ci on i17-* branches; with an id: its steps
T=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt); A=https://api.github.com/repos/yigezhong011-ops/unixnu-ci/actions
g(){ curl -s -H "Authorization: Bearer $T" -H "User-Agent: fuxi-client" "$1"; }
if [ -n "$1" ]; then g "$A/runs/$1/jobs" | python3 -I -c "
import json,sys
for j in json.load(sys.stdin)['jobs']:
    print(j['name'],j['status'],j['conclusion'],j['started_at'])
    for s in j['steps']:
        if s['status']!='queued' and s['conclusion'] not in ('skipped',): print('  ',s['number'],s['name'][:80],s['status'],s['conclusion'])"
else g "$A/runs?per_page=8&event=push" | python3 -I -c "
import json,sys
for r in json.load(sys.stdin)['workflow_runs']: print(r['id'],r['name'][:40],r['head_branch'],r['head_sha'][:7],r['status'],r['conclusion'],r['created_at'])"; fi
