#!/bin/bash
# Local copy of .github/workflows/package.yml (yigezhong011-ops/unixnu-fuxi, branch ios27-stage8-unified) for the Intel macOS VM.
# Same steps and arguments; GitHub caches become plain directories that stay between runs. Claude 2026-12-10.
# Usage: 03-build.sh [branch]    Output: ~/ci/out/<short sha>/ (boot.img, kernel, gpuaddon.json, manifest)
set -euo pipefail
. "$HOME/ci/env.sh"
BRANCH=${1:-ios27-stage8-unified}
OS=ios-27.0.1-24A446-v57ap
W=$HOME/ci/work; T=$HOME/ci/tmp; S=$HOME/ci/secrets
mkdir -p "$W" "$T" "$HOME/ci/out" "$HOME/ci/logs"
export RUNNER_TEMP=$T
# UEFI CLANGPDB needs clang, lld-link, llvm-lib and llvm-rc from one LLVM release (GitHub: Homebrew llvm first in PATH)
export CLANG_BIN=$HOME/ci/env/bin
# libArmDTPlatform.a is rebuilt every package and its archive member dates changed its sha256, so the RELEASE fileset reference
# (build-fileset-release-reference.py, ~9 of the ~17 package minutes) never matched its cache. Apple ar/libtool write zero dates.
export ZERO_AR_DATE=1
cd "$W"
step() { echo; echo "===== $(date +%H:%M:%S) $*"; }

step checkout
if [ ! -d UniXNU-fuxi/.git ]; then git clone -q --recurse-submodules -b "$BRANCH" https://github.com/yigezhong011-ops/unixnu-fuxi.git UniXNU-fuxi; fi
git -C UniXNU-fuxi fetch -q origin "$BRANCH" && git -C UniXNU-fuxi checkout -q -B "$BRANCH" FETCH_HEAD && git -C UniXNU-fuxi submodule update -q --init --recursive
SHA=$(git -C UniXNU-fuxi rev-parse --short HEAD); echo "UniXNU-fuxi $SHA"
UPIN=e6363b89b1dfa90770da61033a337e2fd5e81680
if [ ! -d UniXNU/.git ]; then git clone -q https://github.com/Mrioosts/UniXNU.git UniXNU; fi
git -C UniXNU fetch -q origin $UPIN && git -C UniXNU checkout -q -f --detach $UPIN && git -C UniXNU submodule update -q --init --recursive
step "baseband ADT node + Adreno740 fabdf17 (same edits as the workflow)"
f=UniXNU/scripts/unixnu/devicetree.py
if ! grep -q "'buttons', 'baseband'" "$f"; then
  grep -q "for name in ('defaults', 'options', 'product', 'buttons'):" "$f"
  sed -i '' "s/for name in ('defaults', 'options', 'product', 'buttons'):/for name in ('defaults', 'options', 'product', 'buttons', 'baseband'):/" "$f"
fi
grep -q "'buttons', 'baseband'" "$f"
git -C UniXNU/drivers/Adreno740 fetch -q --depth 1 origin fabdf173f4de125f4e5d09c961539658694e95f6
git -C UniXNU/drivers/Adreno740 checkout -q --detach fabdf173f4de125f4e5d09c961539658694e95f6
# 12-12: UniXNU's deps step (scripts/unixnu/feeds.py update_submodules) runs git submodule update, which puts the
# clean Adreno740 checkout back on the gitlink a8a41de, so fabdf17 (PR #37) never reached a build. With ADRENO_PR37=1
# the gitlink in UniXNU's index is moved too, so the update keeps fabdf17.
if [ "${ADRENO_PR37:-0}" = 1 ]; then
  git -C UniXNU update-index --cacheinfo 160000,fabdf173f4de125f4e5d09c961539658694e95f6,drivers/Adreno740
  echo "Adreno740 gitlink -> $(git -C UniXNU ls-files -s drivers/Adreno740 | cut -c8-14) (ADRENO_PR37=1)"
fi
if [ ! -d uefi-fuxi/.git ]; then git clone -q --recurse-submodules https://github.com/Mrioosts/uefi-fuxi.git uefi-fuxi; fi
git -C uefi-fuxi pull -q --ff-only && git -C uefi-fuxi submodule update -q --init --recursive
if [ ! -d QcaBluetooth/.git ]; then git clone -q https://github.com/UniXNU/QcaBluetooth.git QcaBluetooth; fi
git -C QcaBluetooth checkout -q a47409377c4f150fa8a92e5c6199a1c9bb376e2b
xcodebuild -version

step "platform seed + zap firmware"
seed=$(tr -d ' \r\n' < "$S/chipid"); seed=${seed#0x}
[[ "$seed" =~ ^[0-9a-fA-F]{8,16}$ ]] || { echo "bad chip id in $S/chipid"; exit 1; }
export UNIXNU_UNIQUE_CHIP_ID=$seed
mkdir -p "$T/fuxi-gpu"; cp "$S/a740_zap.mbn" "$T/fuxi-gpu/a740_zap.mbn"
echo "4d6dc27cd353e5833e18c7566e0d7f8d91e2357eb99dac1ff4915d7a581ed587  $T/fuxi-gpu/a740_zap.mbn" | shasum -a 256 -c -
export FUXI_A740_ZAP_MBN=$T/fuxi-gpu/a740_zap.mbn

cd "$W/UniXNU-fuxi"
data_dir="../UniXNU/out/fuxi/$OS/fuxi/fuxi-root"
# FROM_PACKAGE=1: the earlier steps already ran in this work tree (their outputs stay in ~/ci/tmp and UniXNU/out)
if [ -z "${FROM_PACKAGE:-}" ]; then
step "fetch and trust bundle"
python3 ../UniXNU/unixnu fetch -D . --os "$OS" > "$T/fetch.txt" 2>&1 || { tail -40 "$T/fetch.txt"; exit 1; }
static=$(python3 ../UniXNU/unixnu ipsw fetch --os "$OS" -D . StaticTrustCache | tail -n 1)
systemos=$(python3 ../UniXNU/unixnu ipsw fetch --os "$OS" -D . "Cryptex1,SystemTrustCache" | tail -n 1)
python3 ../UniXNU/scripts/bundle-ipsw-trust.py "$T/apple-trust.bundle" "$static" "$systemos"

step "pin ath12k freebsd sources"
FREEBSD_LOCKED=95719d8a895bf8170851e9844d9b4092b1d2b6fe
deps=$W/UniXNU/out/feeds/Ath12kWifi-eb060acf/deps/freebsd
if ! { [ -d "$deps/.git" ] && [ "$(git -C "$deps" rev-parse HEAD)" = "$FREEBSD_LOCKED" ]; }; then
  rm -rf "$deps"; git init -q "$deps"
  git -C "$deps" remote add origin https://github.com/freebsd/freebsd-src.git
  git -C "$deps" fetch -q --depth 1 --filter=blob:none origin "$FREEBSD_LOCKED"
  git -C "$deps" checkout -q FETCH_HEAD
  git -C "$deps" sparse-checkout init --no-cone
fi
test "$(git -C "$deps" rev-parse HEAD)" = "$FREEBSD_LOCKED"

step "gpu addon and owner trust"
# APPLEID=1 (Apple ID 会话, branch ios27-appleid): bundle libFuxiAppleID.dylib; local-only extras from ~/ci/secrets/appleid/
# (relay.txt = Mac relay host:port, fuxi-fpengine = prebuilt engine, fp-engines/ = CoreADI libs). These never go to GitHub.
aid=()
if [ -n "${APPLEID:-}" ]; then
  aid+=(--appleid); A=$S/appleid
  [ -s "$A/relay.txt" ] && aid+=(--absinthe-relay "$(tr -d ' \r\n' < "$A/relay.txt")")
  [ -f "$A/fuxi-fpengine" ] && [ -f "$A/fp-engines/libCoreADI.so" ] && aid+=(--fpengine-bin "$A/fuxi-fpengine" --fp-engines-dir "$A/fp-engines")
  echo "Apple ID extras: ${#aid[@]} args"
fi
python3 scripts/build-fuxi-gpu-addon.py ${aid[@]+"${aid[@]}"} \
  --unixnu ../UniXNU \
  --apple-trust "$T/apple-trust.bundle" \
  --output-addon "$T/gpuaddon.bin" \
  --output-trust "$T/owner-trust.bundle" \
  --target ios27 \
  --wifi \
  --os "$OS" \
  --os-launchd-plist "../UniXNU/out/fuxi/$OS/fuxi/xpc/os-launchd.plist" \
  --bluetooth \
  --qca-bluetooth drivers/QcaBluetooth \
  --os-bt-dir "../UniXNU/out/fuxi/$OS/fuxi/os-bt"

step "root policies"
python3 scripts/prepare-fuxi-root-policies.py --os "$OS" --raw-dir "$T/fuxi-raw" --update-profile

step "data seed"
python3 scripts/prepare-fuxi-data-seed.py --os "$OS" --output "$data_dir/fuxi-data.dbr" --report "$data_dir/fuxi-data.json" \
  --gib 119 --reuse --skip-setup --update-defconfig configs/fuxi_defconfig
fi

step package
scripts/package.sh --os "$OS" --uefi ../uefi-fuxi --edk2 ../uefi-fuxi/Mu_Basecore \
  --owner-trust-cache "$T/owner-trust.bundle" --gpu-addon "$T/gpuaddon.bin" --data-ramdisk "$data_dir/fuxi-data.dbr"
cp "$T/gpuaddon.json" "../UniXNU/out/fuxi/$OS/fuxi/gpuaddon.json"

step "collect"
O=$HOME/ci/out/$SHA; mkdir -p "$O"
B=../UniXNU/out/fuxi/$OS/fuxi
cp "$B/boot/boot.img" "$B/kernel/kernel.json" "$B/gpuaddon.json" "$O/"
cp "$B/package.manifest.json" "$O/" 2>/dev/null || true
ls -la "$O"
echo "BUILD DONE $SHA"
