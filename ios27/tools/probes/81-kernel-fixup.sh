#!/bin/bash
# Read-only (Claude 12-11): kernel side of /chosen/text-fixups: how "image,offset,old,new" maps to a VA/page. Text only.
cd ~/ci/work/UniXNU || exit 0
f=$(git grep -l 'text-fixups\|text_fixups' -- 'patches/*' 'xnu*' 'bsd/*' 2>/dev/null | head -5); echo "files: $f"
p=$(ls patches/xnu/native-text-fixup.patch 2>/dev/null)
[ -n "$p" ] && grep -n -E '^\+.*(image|offset|fixup|strtoul|dyld|subcache|vmaddr|base)' "$p" | head -60 | cut -c1-200
