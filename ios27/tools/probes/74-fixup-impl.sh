#!/bin/bash
# Read-only (Claude 12-11): which DSC subcache holds libTelephonyCapabilities, and how text_fixups entries are applied (offset base). Text only.
. ~/ci/env.sh
DSC=~/ci/dsc/dyld_shared_cache_arm64e
ls ~/ci/dsc/ | grep -E '^dyld_shared_cache_arm64e' | head -20
echo "--- subcache holding the image (fileoff 0x04fa7000 in its file)"
for f in ~/ci/dsc/dyld_shared_cache_arm64e.0*; do [ -f "$f" ] || continue; sz=$(stat -c %s "$f" 2>/dev/null); echo "$f $sz"; done | head -12
echo "--- applier"
cd ~/ci/work/UniXNU-fuxi 2>/dev/null || exit 0
git grep -n -E 'text_fixup|textFixup|TEXT_FIXUP|text-fixup' -- ':!board.toml' 2>/dev/null | head -12 | cut -c1-200
f=$(git grep -l -E 'text_fixup|textFixup|TEXT_FIXUP|text-fixup' -- ':!board.toml' 2>/dev/null | head -1)
[ -n "$f" ] && git grep -n -i -E 'fileoff|file_offset|offset|subcache|image' -- "$f" 2>/dev/null | head -25 | cut -c1-200
