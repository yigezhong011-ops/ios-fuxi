#!/bin/bash
# Read-only (Claude 12-11): which subcache file contains VA 0x1cd3b23f0 (mapping ranges). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc info "$DSC" --mappings 2>/dev/null | head -5 | cut -c1-200
ipsw dsc info "$DSC" --mappings 2>/dev/null | grep -n -i -E '1cd|1c[0-9a-f]{2}[0-9a-f]{5}|Cache \(' | awk -F: '{print}' | head -4 | cut -c1-200
