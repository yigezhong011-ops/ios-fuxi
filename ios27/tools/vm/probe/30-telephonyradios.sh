#!/bin/bash
# Local read-only probe, round 30 (Claude 2026-12-10): how TelephonyRadiosGetRadio / GetRadioVendor decide (MobileGestalt key,
# ADT property, product table). Text only. v2: fixed addresses (symaddr also lists undefined imports at 0x0).
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
for A in 0x1a7c49968 0x1a7c499b0 0x1a7c85764; do
  echo "##### $A $(ipsw dsc a2s "$DSC" $A 2>&1 | grep -o -E 'dylib=[^ ]+|image=[^ ]+' | head -1)"
  ipsw dsc disass "$DSC" --vaddr $A --count 90 --demangle 2>&1 | sed -E 's/^ *//' | grep -E '; "|bl\s|blraa|\bb\s+_|cmp|mov\s+w0, #|ret|adrp' | grep -v -E 'stack_chk|Block_|operator delete|~' | cut -c1-200 | head -45
done
echo "##### libTelephonyUtil* strings"
for K in BasebandChip baseband-chip RadioVendor radio-vendor "baseband-type" BasebandFirmware modem-type ice19 mav20 mav25 Qualcomm "device-tree" IODeviceTree; do
  ipsw dsc str "$DSC" "$K" 2>/dev/null | grep -i 'image=libTelephonyUtil' | cut -c1-150 | head -4
done
echo done
