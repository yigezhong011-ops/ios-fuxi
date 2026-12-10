#!/bin/bash
# Claude 2026-12-10 night: where the text-fixup mechanism lives and how it is fed (source grep, text only).
cd ~/ci/work/UniXNU-fuxi
git log -1 --format='%h %s' | cut -c1-80
git grep -n -i -E 'text.?fixup|text_fixups|VirtualAudio,10e6e4|fuxi-text-fixup' -- . ':!*.bin' | cut -c1-220 | head -40
echo "##### bridge PCIControl"
sed -n '1660,1760p' package/coachz_baseband.cpp
