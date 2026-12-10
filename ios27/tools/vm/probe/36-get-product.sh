#!/bin/bash
# Local read-only probe, round 36 (Claude 2026-12-10): on fuxi TelephonyRadiosGetProduct() returns 0 (radio 0). How is the
# product derived from the hardware model info, and what makes it 0? Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-170; }
echo "##### TelephonyRadiosGetProduct"
d 0x1a7c85764 40
echo "##### symbols with Product in libTelephonyUtilDynamic"
ipsw dsc symaddr "$DSC" --image libTelephonyUtilDynamic.dylib 2>/dev/null | grep -i 'product' | grep -v -E '^0x0+:' | cut -c1-150 | head -30
echo "##### GetHardwareModel"
d 0x1a7c877ec 20
echo done
