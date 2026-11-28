#!/bin/bash
# Claude 2026-11-28: ci-runs.sh : list the newest unixnu-ci runs (no dispatch).
export TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
python3 -I - <<'PY'
import json, os, urllib.request
r = urllib.request.Request('https://api.github.com/repos/pyhs5g27vr-hue/unixnu-ci/actions/runs?per_page=4',
    headers={'Authorization': 'Bearer ' + os.environ['TOKEN'], 'User-Agent': 'fuxi-client', 'Accept': 'application/vnd.github+json'})
for x in json.load(urllib.request.urlopen(r, timeout=60))['workflow_runs']:
    print('RUN:', x['id'], x['status'], x['conclusion'], x['head_sha'][:8], x['created_at'])
PY
