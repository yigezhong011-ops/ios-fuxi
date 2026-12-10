#!/bin/bash
# Apple ID 会话：只读查 gpuaddon 前缀在我们分支和 UniXNU 里如何挂载（Claude 2026-12-10）
cd ~/ci/work
echo "== bluetooth-lib / wifi-bin / fp-engines / ngpu/etc in fuxi patches+scripts"
grep -rln -E 'bluetooth-lib|wifi-bin' UniXNU-fuxi/patches UniXNU-fuxi/scripts UniXNU/scripts UniXNU/patches 2>/dev/null | head
grep -rn -E '"bluetooth-lib|"wifi-bin|ngpu/(etc|fp-engines|wifi-bin|bluetooth-lib)' UniXNU-fuxi/patches UniXNU/patches UniXNU/xnu-patches 2>/dev/null | cut -c1-200 | head -20
echo "== how ngpu prefixes are extracted"
grep -rn -E 'ngpu' UniXNU/scripts/addon-add-dir.py UniXNU/scripts/make-gpu-addon.py 2>/dev/null | cut -c1-200 | head -10
echo "== BT in our gpu-addon script"
sed -n 1055,1095p UniXNU-fuxi/scripts/build-fuxi-gpu-addon.py
echo "== remote head"; git -C UniXNU-fuxi ls-remote origin ios27-stage8-unified
