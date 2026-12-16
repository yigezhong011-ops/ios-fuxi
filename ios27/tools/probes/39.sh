#!/bin/bash
# Local read-only probe, round 39 (Claude 2026-12-10): GestaltIos::getHardwareModelName and the HardwareModel block — which
# MobileGestalt keys they read (strings / CFSTR refs) and what they parse. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-200; }
echo "##### getHardwareModelName"
d 0x1a7c918d0 160 | grep -E '; |bl\s|cmp|mov\s+w[0-9]+, #|b\.|cb|ret' | head -120
echo "##### HardwareModel block"
d 0x1a7c87834 120 | grep -E '; |bl\s|cmp|mov\s+w[0-9]+, #|b\.|cb|ret' | head -90
echo done
