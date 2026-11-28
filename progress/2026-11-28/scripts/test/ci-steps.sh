#!/bin/bash
# Claude 2026-11-28: ci-steps.sh RUN_ID : step status of each job in a unixnu-ci run.
export TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
python3 -I - "$1" <<'PY'
import json, os, sys, urllib.request
r = urllib.request.Request(f'https://api.github.com/repos/pyhs5g27vr-hue/unixnu-ci/actions/runs/{sys.argv[1]}/jobs',
    headers={'Authorization': 'Bearer ' + os.environ['TOKEN'], 'User-Agent': 'fuxi-client', 'Accept': 'application/vnd.github+json'})
for j in json.load(urllib.request.urlopen(r, timeout=60))['jobs']:
    print('job', j['name'], j['status'], j['conclusion'])
    for s in j['steps']:
        if s['status'] != 'queued': print('  ', s['number'], s['name'][:60], s['status'], s['conclusion'])
PY
