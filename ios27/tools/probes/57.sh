#!/bin/bash
# Local read-only probe, round 57 (Claude 2026-12-10 night): capabilities::ipc::typeInternal / typeInternalForVendor table and
# the bit supportsPCI tests. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-200; }
echo "===== supportsPCI full"; d 0x1cd3a82d4 28
echo "===== typeInternal"; d 0x1cd3cca20 34
echo "===== typeInternalForVendor"; d 0x1cd3ccaa4 6
echo "===== operator&"; d 0x1cd3cd078 6
python3 - <<'PY'
import re, subprocess, os
DSC = os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e')
out = subprocess.run(['ipsw', 'dsc', 'disass', DSC, '--vaddr', '0x1cd3ccaa4', '--count', '6'], capture_output=True, text=True).stdout
regs = {}
for l in out.splitlines():
    m = re.search(r'adrp\s+(x\d+), (0x[0-9a-f]+)', l)
    if m: regs[m.group(1)] = int(m.group(2), 16)
    m = re.search(r'add\s+(x\d+), (x\d+), #(0x[0-9a-f]+)', l)
    if m and m.group(2) in regs:
        a = regs[m.group(2)] + int(m.group(3), 16)
        d = subprocess.run(['ipsw', 'dsc', 'dump', DSC, hex(a), '--size', '0x20'], capture_output=True, text=True).stdout
        print('table at', hex(a)); print(d)
PY
echo done
