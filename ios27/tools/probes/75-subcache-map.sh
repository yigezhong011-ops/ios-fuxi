#!/bin/bash
# Read-only (Claude 12-11): which DSC subcache file maps VA 0x1cd3b23f0 and its file offset inside that file. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
VA=$((0x1cd3b23f0))
ipsw dsc info "$DSC" 2>/dev/null | grep -iE 'subcache|mapping|vmaddr|fileoff|\.0[0-9]|\.[1-2][0-9]' | head -60 | cut -c1-200
