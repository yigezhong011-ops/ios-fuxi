#!/bin/bash
# Local read-only probe, round 27 (Claude 2026-12-10): the service-name -> variant map that probeVariant() walks,
# and how isServicePresent() matches (IOServiceMatching = class, or IOServiceNameMatching = name). Text output only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
dis() { ipsw dsc disass "$DSC" --vaddr "$1" --count "${2:-160}" --demangle 2>&1 | sed -E 's/^ *//' | cut -c1-200; }
echo "##### probeVariant block_invoke (map init) 0x2c091afbc"
dis 0x2c091afbc 60 | grep -v -E '^\s*$'
echo "##### isServicePresent"
A=$(ipsw dsc symaddr "$DSC" --image libPCITransport.dylib 2>/dev/null | grep 'isServicePresent' | grep -o -E '^0x[0-9a-f]+' | head -1)
echo "at $A"; [ -n "$A" ] && dis $A 60 | grep -E '; "|bl\s|blr|cbz|cbnz|ret'
echo "##### variant strings in libPCITransport"
ipsw dsc str "$DSC" "AppleBaseband" 2>/dev/null | grep 'image=libPCITransport' | cut -c1-160
ipsw dsc str "$DSC" "ConvergedIPC" 2>/dev/null | grep 'image=libPCITransport' | cut -c1-160
ipsw dsc str "$DSC" "dale" 2>/dev/null | grep 'image=libPCITransport' | cut -c1-160
echo done
