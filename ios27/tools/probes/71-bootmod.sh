#!/bin/bash
# Read-only (Claude 12-11): where the "boot.mod" start-stage client is registered in libBasebandManager, and what it waits for. Text only.
. ~/ci/env.sh
[ -s /tmp/bm.txt ] || ipsw dsc disass ~/ci/dsc/dyld_shared_cache_arm64e --image libBasebandManager.dylib --demangle 2>/dev/null | sed -E 's/^ *//' > /tmp/bm.txt
echo "--- lines mentioning boot.mod"
grep -n -E '; "boot\.mod"|boot\.mod' /tmp/bm.txt | head -10 | cut -c1-180
echo "--- functions around the first reference"
n=$(grep -n -E '; "boot\.mod"' /tmp/bm.txt | head -1 | cut -d: -f1)
[ -n "$n" ] && awk -v s=$((n-60)) -v e=$((n+25)) 'NR>=s && NR<=e' /tmp/bm.txt | grep -E '^[^ 0-9]|bl |; "' | cut -c1-170 | head -60
