#!/bin/bash
# Local read-only probe, round 48 (Claude 2026-12-10 night): who calls BootModule::changeState_sync (libBasebandManager),
# and the log strings / checks in each caller just before the call — what the first boot state change waits for. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-200; }
A=$(ipsw dsc symaddr "$DSC" __ZN10BootModule16changeState_syncENS_5StateE --image libBasebandManager.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
echo "changeState_sync @ $A"
ipsw dsc xref "$DSC" "$A" --image libBasebandManager.dylib 2>/dev/null | grep -vE 'Loading|Searching|XREFS' > /tmp/cs-x.txt
cat /tmp/cs-x.txt | head -40
echo "##### state names (table near 'Unknown')"
ipsw dsc str "$DSC" --image libBasebandManager.dylib 2>/dev/null | grep -E '"(Off|Booting|Booted|Ready|Reset|Dead|Shutdown|PoweringOff|Unknown|Fake|Boot|Running|Init)' | head -30
while read -r addr rest; do
  [ -z "$addr" ] && continue
  echo "===== xref $addr $rest"
  s=$(printf '0x%x' $((addr - 0xc0)))
  d "$s" 52 | grep -E '; "|bl\s|cmp|mov\s+w1, #|b\.|cb|tb' | tail -18
done < <(grep -oE '^0x[0-9a-f]+: .*' /tmp/cs-x.txt | sed -E 's/: / /' | head -14)
echo done
