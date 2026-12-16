#!/bin/bash
# Local read-only probe, round 31 (Claude 2026-12-10): libTelephonyUtilDynamic product -> radio -> vendor.
# How the product is determined (MobileGestalt / sysctl), and the radio/vendor names. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
I=libTelephonyUtilDynamic.dylib
ipsw dsc symaddr "$DSC" --image $I 2>/dev/null | grep -E 'TelephonyRadios' | grep -v -E '^0x0+:|stub' | cut -c1-160 | sort -u | tee /tmp/rs.txt
dis() { ipsw dsc disass "$DSC" --vaddr "$1" --count "${2:-100}" --demangle 2>&1 | sed -E 's/^ *//' | grep -E '; "|bl\s|\bb\s+_|cmp|mov\s+w0, #|ret' | grep -v -E 'stack_chk|Block_|~' | cut -c1-200 | head -${3:-50}; }
for N in __TelephonyRadiosDetermineProduct __TelephonyRadiosDetermineRadio _TelephonyRadiosGetVendorFromRadio _TelephonyRadiosGetRadioString _TelephonyRadiosGetVendorString _TelephonyRadiosGetProductString; do
  A=$(grep -E " $N\$" /tmp/rs.txt | grep -o -E '^0x[0-9a-f]+' | head -1)
  echo "##### $N @ $A"; [ -n "$A" ] && dis $A 140 60
done
echo "##### radio / vendor name strings"
for K in kTelephonyRadio kTelephonyRadioVendor Mav ICE Ice Sinope Unknown; do ipsw dsc str "$DSC" "$K" 2>/dev/null | grep "image=$I" | cut -c1-120 | head -12; done
echo done
