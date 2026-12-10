#!/bin/bash
# One-off: the 24A446 dyld shared cache for local read-only probes (user OK 2026-12-10). It stays in the VM (~/ci/dsc).
# Same preparation as .github/workflows/probe-abm-virtual.yml (prepare-fuxi-root-policies.py --keep-dmg). Claude 2026-12-10.
set -euo pipefail
. ~/ci/env.sh
D=~/ci/dsc; mkdir -p "$D"
if ls "$D"/dyld_shared_cache_arm64e >/dev/null 2>&1; then echo "DSC already there"; ls -la "$D" | head; exit 0; fi
cd ~/ci/work/UniXNU-fuxi
python3 scripts/prepare-fuxi-root-policies.py --os ios-27.0.1-24A446-v57ap --raw-dir "$HOME/ci/tmp/fuxi-raw" --build-tables --keep-dmg
DMG=~/ci/work/UniXNU/out/ipsw/24A446/043-69319-711.dmg
ls -la "$DMG"
M=/tmp/m1-dsc; mkdir -p $M
hdiutil attach -nobrowse -readonly -noverify -noautofsck -mountpoint $M "$DMG" >/dev/null
cp $M/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64e* "$D"/
hdiutil detach $M >/dev/null
rm -f "$DMG"
du -sh "$D"; echo "DSC READY"
