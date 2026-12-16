#!/bin/bash
# Read-only (Claude 12-11): segment mapping rows of subcache .10 in the DSC (VA, size, file offset). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc info "$DSC" 2>&1 | awk '/Cache \(\.10\)/{f=1} /Cache \(\.11\)/{f=0} f' | head -30 | cut -c1-200
echo "--- ls .10 size"; ls -l ~/ci/dsc/dyld_shared_cache_arm64e.10 2>/dev/null | cut -c1-200
