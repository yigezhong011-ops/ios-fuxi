#!/bin/bash
# Read-only (Claude 12-11): the code that turns a text_fixups entry "image,offset,old,new" into a file write. Text only.
cd ~/ci/work/UniXNU-fuxi || exit 0
git grep -n -E 'text_fixups' -- ':!board.toml' | cut -c1-200 | head -12
f=$(git grep -l -E 'text_fixups' -- ':!board.toml' | head -1)
echo "file: $f"
[ -n "$f" ] && git grep -n -E 'fixup|split|old|new|offset|seek|pwrite|fwrite|bytes' -- "$f" | cut -c1-200 | head -40
