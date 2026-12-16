#!/bin/bash
# Read-only (Claude 12-11): raw layout of the DSC subcache list (first lines), to read each subcache's address range. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc info "$DSC" 2>&1 | sed -n '1,30p' | cut -c1-200
echo "---- ipsw dsc info subcache address lines"
ipsw dsc info "$DSC" 2>&1 | grep -n -E '0x1[89a-f][0-9a-f]{6}|0x1c[0-9a-f]{7}' | head -12 | cut -c1-200
