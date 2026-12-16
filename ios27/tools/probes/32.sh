#!/bin/bash
# Local read-only probe, round 32 (Claude 2026-12-10): _TelephonyRadiosDetermineRadio (libTelephonyUtilDynamic) - what it reads
# (MobileGestalt key, IORegistry / ADT property, sysctl) to pick the radio. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc disass "$DSC" --vaddr 0x1a7c817d8 --count 700 --demangle 2>&1 | sed -E 's/^ *//' \
 | grep -E '; "|bl\s|\bb\s+_|blraa|cmp\s+w[0-9]+, #|mov\s+w[0-9]+, #0x[0-9a-f]+$|retab' | grep -v -E 'stack_chk|Block_|~|_objc_release|_CFRelease' | cut -c1-200 | head -160
echo done
