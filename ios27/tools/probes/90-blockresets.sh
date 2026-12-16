#!/bin/bash
# Read-only (Claude 12-11): locate capabilities::abs::shouldBlockResets in libTelephonyCapabilities (24A446), its first 8 instructions, and its subcache file offset. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
S=__ZN12capabilities3abs17shouldBlockResetsEv
a=$(ipsw dsc symaddr "$DSC" $S --image libTelephonyCapabilities.dylib 2>/dev/null | grep -oE '0x[0-9a-f]{9}' | head -1)
echo "symaddr: $a"
[ -n "$a" ] && ipsw dsc disass "$DSC" --vaddr "$a" --count 8 2>/dev/null | sed -E 's/^ *//' | head -10
