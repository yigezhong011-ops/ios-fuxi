#!/bin/bash
# Local read-only probe, round 56 (Claude 2026-12-10 night): capabilities::ipc::supportsPCI() and related ipc capability
# functions in libTelephonyCapabilities — what they read (radio, product, vendor, MG keys). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
d() { ipsw dsc disass "$DSC" --vaddr "$1" --count "$2" --demangle 2>/dev/null | sed -E 's/^ *//' | cut -c1-200; }
ipsw dsc symaddr "$DSC" --image libTelephonyCapabilities.dylib 2>/dev/null | grep -E 'capabilities3ipc' | grep -vE 'guard|cold' | cut -c1-140 | sort -u | head -40
for s in __ZN12capabilities3ipc11supportsPCIEv __ZN12capabilities3ipc4kindEv __ZN12capabilities3ipc13supportsACIPCEv __ZN12capabilities3ipc12supportsHSICEv; do
  a=$(ipsw dsc symaddr "$DSC" "$s" --image libTelephonyCapabilities.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
  echo "===== $s @ $a"
  [ -n "$a" ] && d "$a" 60 | grep -E '; "|bl\s|\bb\s|cmp|mov\s+w[0-9]+, #|b\.|cbn?z|tbn?z|ret|csel|cset' | head -40
done
echo done
