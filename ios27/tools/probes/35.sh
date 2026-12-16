#!/bin/bash
# Local read-only probe, round 35 (Claude 2026-12-10): how libTelephonyUtilDynamic turns the MobileGestalt model into a product
# enum; find the string table (e.g. "V57AP" / "iPhone18,3") and its enum. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-170; }
echo "##### TelephonyUtilParseHardwareModel"
d 0x1a7c68060 70
echo "##### SetHardwareModelFromString"
d 0x1a7c86fa8 25
echo "##### GestaltIos::getHardwareModelName"
d 0x1a7c918d0 70 | grep -E '; "|bl\s|cmp|mov\s+w[0-9]+, #' | head -40
echo "##### strings"
for s in V57AP v57ap D9 "iPhone18," HWModelStr; do echo "-- $s"; ipsw dsc str "$DSC" "$s" 2>/dev/null | grep -i -E 'TelephonyUtil' | head -8; done
echo done
