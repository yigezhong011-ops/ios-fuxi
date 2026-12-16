#!/bin/bash
# Read-only (Claude 12-11): how payload.py applies text_fixups (offset base, image name matching). Text only.
cd ~/ci/work/UniXNU || exit 0
grep -n -E 'text_fixup' scripts/unixnu/payload.py | head -20 | cut -c1-200
echo ---
n=$(grep -n -E 'text_fixup' scripts/unixnu/payload.py | head -1 | cut -d: -f1)
[ -n "$n" ] && sed -n "$((n-5)),$((n+60))p" scripts/unixnu/payload.py | cut -c1-200
echo "--- test"
sed -n 1,40p tests/codesign/test_text_fixup.py | cut -c1-200
