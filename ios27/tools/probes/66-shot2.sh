#!/bin/bash
cd ~/ci/work
find . -iname '*screenshot*' -not -path '*/.git/*' 2>/dev/null | head -20
f=$(find . -name 'QcomUsbScreenshot.c' -not -path '*/.git/*' | head -1); echo "src: $f"
[ -n "$f" ] && grep -n -E 'SCREENSHOT|"SHOT|strncmp|memcmp|command|magic|header' "$f" | head -30 | cut -c1-200
d=$(dirname "$(dirname "$f")"); grep -rIn -i 'screenshot' "$d"/README* "$d"/docs "$d"/tools 2>/dev/null | head -15 | cut -c1-200
