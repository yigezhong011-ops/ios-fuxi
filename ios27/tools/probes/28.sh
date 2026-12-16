#!/bin/bash
# Local read-only probe, round 28b (Claude 2026-12-10): which matching helper libPCITransport imports. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc macho "$DSC" libPCITransport.dylib --json 2>/dev/null | grep -o -E '"_IOService[A-Za-z]*Matching[A-Za-z]*"' | sort -u
ipsw dsc macho "$DSC" libPCITransport.dylib 2>/dev/null | grep -E 'IOService[A-Za-z]*Matching' | sort -u | head
echo "--- bridge source in VM repo"
cd ~/ci/work/UniXNU-fuxi 2>/dev/null && git grep -n -E 'AppleBasebandPCIControl|setName\(|IOProviderClass|OSDefineMetaClassAndStructors' -- '*coachz_baseband*' '*QcomBaseband*' | head -30
echo done
