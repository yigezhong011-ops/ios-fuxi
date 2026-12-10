#!/bin/bash
# Local read-only probe, round 29 (Claude 2026-12-10): where capabilities::radio::vendor() and radiointernal::chipID() get
# their answer (MobileGestalt key, ADT property, IOKit). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
I=libTelephonyCapabilities.dylib
for S in '__ZN12capabilities5radio6vendorEv$' '__ZN12capabilities13radiointernal6chipIDEv$' '__ZN12capabilities13radiointernalL7sChipIDE14TelephonyRadio$'; do
  A=$(ipsw dsc symaddr "$DSC" --image $I 2>/dev/null | grep -E "$S" | grep -o -E '^0x[0-9a-f]+' | head -1)
  echo "##### $S @ $A"; [ -z "$A" ] && continue
  ipsw dsc disass "$DSC" --vaddr $A --count 140 --demangle 2>&1 | sed -E 's/^ *//' | grep -E '; "|bl\s|blraa|cmp|mov\s+w0, #|ret' | grep -v -E 'stack_chk|Block_|operator delete|~' | cut -c1-200 | head -60
done
echo "##### radio vendor / chip strings in $I"
for K in BasebandChip baseband-chip chip-id ChipID RadioVendor kBaseband modem-type; do ipsw dsc str "$DSC" "$K" 2>/dev/null | grep "image=$I" | cut -c1-150 | head -5; done
echo done
