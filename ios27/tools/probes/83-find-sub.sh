#!/bin/bash
# Read-only (Claude 12-11): find the subcache whose segment covers VA 0x1cd3b23f0, with its file offset. Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ipsw dsc info "$DSC" 2>&1 | awk '
/Cache \(\./ {cache=$0; sub(/.*Cache \(/,"",cache); sub(/\).*/,"",cache)}
/^ *__[A-Za-z_]+ *\|/ {
  n=split($0,a,"|"); addr=a[5]; gsub(/ /,"",addr); fo=a[6]; gsub(/ /,"",fo);
  if (addr ~ /^0x1c/ || addr ~ /^0x1cd/) print cache, a[1], addr, fo, a[4]
}' | head -40 | cut -c1-200
