#!/bin/bash
# Claude 2026-12-10 night: board.toml text_fixups block and the code that applies them (text only).
cd ~/ci/work/UniXNU-fuxi
sed -n '95,125p' board.toml
echo "##### consumers"
git grep -n -E 'text_fixups|text_fixup|TEXT_FIXUP|textFixup' -- ':!board.toml' | cut -c1-200 | head -20
f=$(git grep -l -E 'text_fixup|TEXT_FIXUP' -- 'patches/*' 'package/*' 'scripts/*' | head -3)
echo "files: $f"
for x in $f; do echo "===== $x"; git grep -n -E 'text_fixup|TEXT_FIXUP|shared cache|dyld_shared|sc_|cs_|vm_fault|offset|image' -- "$x" | cut -c1-200 | head -40; done
