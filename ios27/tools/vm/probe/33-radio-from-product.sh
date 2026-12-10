#!/bin/bash
# Local read-only probe, round 33 (Claude 2026-12-10): libTelephonyUtilDynamic product -> radio -> vendor tables, and how the
# product enum is chosen (which string/model it compares). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
full() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-170; }
echo "##### GetRadioFromProduct / GetVendorFromRadio / GetVendorFromProduct"
full 0x1a7c857f4 40
echo "##### GetProduct block (DetermineProduct): first 120 instructions"
full 0x1a7c85898 10
A=$(ipsw dsc symaddr "$DSC" --image libTelephonyUtilDynamic.dylib 2>/dev/null | grep -E 'DetermineProduct|GetProductInternal|ProductInternal' | grep -v -E '^0x0+:' | grep -o -E '^0x[0-9a-f]+' | head -3)
echo "product fns: $A"
for X in $A; do echo "== $X"; full $X 80 | grep -E '; "|bl\s|\bb\s+_|cmp|ret' | head -40; done
echo "##### model strings near the product table"
ipsw dsc str "$DSC" "iPhone18" 2>/dev/null | grep -i 'libTelephonyUtil' | head
ipsw dsc str "$DSC" "V57" 2>/dev/null | grep -i 'libTelephonyUtil' | head
ipsw dsc str "$DSC" "v57" 2>/dev/null | grep -i 'libTelephonyUtil' | head
echo done
