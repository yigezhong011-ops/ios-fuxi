#!/bin/bash
# Claude 2026-12-10 night: is VirtualAudio in the DSC (so text_fixups reach DSC images)? docs on fixups; shouldBoot bytes.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
cd ~/ci/work/UniXNU-fuxi
ipsw dsc info "$DSC" --dylibs 2>/dev/null | grep -iE 'VirtualAudio|libTelephonyCapabilities' | head -5
echo "##### docs"
grep -rIl -i 'fixup' docs tools xtask scripts 2>/dev/null | head -10
grep -rIn -i 'text_fixup\|text-fixup\|fixups' docs tools scripts 2>/dev/null | cut -c1-220 | head -25
ls
echo "##### shouldBoot"
a=$(ipsw dsc symaddr "$DSC" __ZN12capabilities3abs10shouldBootEv --image libTelephonyCapabilities.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
echo "shouldBoot @ $a"
ipsw dsc disass "$DSC" --vaddr "$a" --count 8 2>/dev/null | sed -E 's/^ *//'
ipsw dsc macho "$DSC" libTelephonyCapabilities.dylib 2>/dev/null | grep -iE '__TEXT|vmaddr|fileoff' | head -8
