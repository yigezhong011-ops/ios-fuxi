#!/bin/bash
# Local read-only probe, round 34 (Claude 2026-12-10): dump product->radio (0x1a7ccbd38, products 0x21..0xda) and radio->vendor
# (0x1a7ccc020, radios 1..20) tables, and how the hardware model enum is chosen. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
echo "##### product->radio (index = product-0x21)"
ipsw dsc dump "$DSC" 0x1a7ccbd38 --size 0x2e8 2>/dev/null | head -60
echo "##### radio->vendor (index = radio-1)"
ipsw dsc dump "$DSC" 0x1a7ccc020 --size 0x50 2>/dev/null
echo "##### hardware model determination"
A=$(ipsw dsc symaddr "$DSC" --image libTelephonyUtilDynamic.dylib 2>/dev/null | grep -E 'HardwareModel|DetermineProduct|ProductFromString|ModelFromString' | cut -c1-140)
echo "$A"
for X in $(echo "$A" | grep -o -E '^0x[0-9a-f]+' | grep -v -E '^0x0+$' | head -4); do echo "== $X"; ipsw dsc disass "$DSC" --vaddr $X --count 60 --demangle 2>&1 | sed -E 's/^ *//' | grep -E '; "|bl\s|cmp|mov\s+w[0-9]+, #0x' | cut -c1-150 | head -30; done
echo done
