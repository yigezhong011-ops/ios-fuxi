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
# Claude 12-13: UP1213=1 moves GopFramebuffer to f39d82b (12-11 direct-scanout fence/DCVS/scaled swap) and RamBlock to
# 6064725 (larger direct staging), gitlinks too so the deps step keeps them; QcaBluetooth goes to 745fa87 (LE scan coex).
if [ "${UP1213:-0}" = 1 ]; then
  pairs="RamBlock:6064725"; [ "${UP1213_GOP:-0}" = 1 ] && pairs="GopFramebuffer:f39d82b $pairs"  # 12-13: f39d82b breaks build-fuxi-legacy-display-27 anchors #3 #9 #10
  for pair in $pairs; do
    d=${pair%%:*}; c=${pair##*:}
    git -C UniXNU/drivers/$d fetch -q https://github.com/UniXNU/$d.git main:refs/remotes/up/main
    full=$(git -C UniXNU/drivers/$d rev-parse "$c^{commit}")
    git -C UniXNU/drivers/$d checkout -q --detach $full
    git -C UniXNU update-index --cacheinfo 160000,$full,drivers/$d
    echo "$d gitlink -> $(git -C UniXNU ls-files -s drivers/$d | cut -c8-14) (UP1213=1)"
  done
fi
# 12-13 (Claude): UP1213_GOP51=1 applies patch 51 (r311 2 ms VSync-to-latch lead) on top of the pinned GopFramebuffer;
# the patch lives in the repo, the submodule gets a local commit and the gitlink follows it.
if [ "${UP1213_GOP51:-0}" = 1 ]; then
  g=UniXNU/drivers/GopFramebuffer
  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/51-gop-r311-2ms-vsync-lead.patch" && \
  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: r311 2 ms vsync lead (patch 51)" && \
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer
  echo "GopFramebuffer patch 51 -> $(git -C $g rev-parse --short HEAD)"
fi
# 12-14 (Claude): UP1214_GOP10=1 applies GopFramebuffer PR 10 (fence poll 200->100 us, latch poll 500->200 us) rebased on f39d82b.
if [ "${UP1214_GOP10:-0}" = 1 ]; then
  g=UniXNU/drivers/GopFramebuffer
  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/10-gop-pr10-poll-cadence.patch" && \
  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: PR 10 poll cadence" && \
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer
  echo "GopFramebuffer PR 10 -> $(git -C $g rev-parse --short HEAD)"
fi
# 12-14 (Claude): UP1214_GOP16=1 applies GopFramebuffer PR 16 (hardware DPU VBlank IRQ hooks, retireSwap wedge fix) after PR 10;
# the board hooks are in package/LegacyDisplayProbe.cpp and stay off unless fvb=1.
if [ "${UP1214_GOP16:-0}" = 1 ]; then
  g=UniXNU/drivers/GopFramebuffer
  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/16-gop-pr16-hw-vblank.patch" && \
  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: PR 16 hw vblank" && \
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer
  echo "GopFramebuffer PR 16 -> $(git -C $g rev-parse --short HEAD)"
fi
# 12-16 (Claude): UP1216_FI=1 applies the frame info notifications (Kerfand 041cb5756) after PR 10 and PR 16; branch ios27-fi-1216 needs it.
if [ "${UP1216_FI:-0}" = 1 ]; then
  g=UniXNU/drivers/GopFramebuffer
  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/1216-kerfand-frame-info.patch" && \
  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: frame info notifications" && \
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer
  echo "GopFramebuffer frame info -> $(git -C $g rev-parse --short HEAD)"
fi
# 12-16 (Claude): UP1216_TE=1 applies the late frame counters and the tear-effect time hook after the frame info patch; the interrupt itself is
# in package/LegacyDisplayProbe.cpp and stays off unless fvb=2 or 3.
if [ "${UP1216_TE:-0}" = 1 ]; then
  g=UniXNU/drivers/GopFramebuffer
  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/1216-fuxi-te-late.patch" && \
  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: late frame counters, tear-effect time" && \
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer
  echo "GopFramebuffer tear effect -> $(git -C $g rev-parse --short HEAD)"
fi
# Claude 12-13: UP1213_METAL=1 merges upstream open PRs that Gemini checked (all mergeable, no iOS 26/iPadOS-only parts):
# AdrenoMetal bfb49d4 + #89 (less placement retention / function reflection: app first frame) + #85 #87 #88 (compat),
# Adreno740 fabdf17 + #35 (release non-pool IOMemoryMap in dropViews: vm_map/ASID leak on Metal app exit).
# The merge commits exist only locally; the gitlinks point at them so the deps step keeps them.
if [ "${UP1213_METAL:-0}" = 1 ]; then
  for spec in "AdrenoMetal:bfb49d4:89 85 87 88" "Adreno740:fabdf173f4de125f4e5d09c961539658694e95f6:35"; do
    d=${spec%%:*}; rest=${spec#*:}; c=${rest%%:*}; prs=${rest#*:}; m=UniXNU/drivers/$d
    [ "$(git -C $m rev-parse --is-shallow-repository)" = true ] && git -C $m fetch -q --unshallow https://github.com/UniXNU/$d.git
    git -C $m fetch -q https://github.com/UniXNU/$d.git main:refs/remotes/up/main
    git -C $m reset -q --hard && git -C $m checkout -q --detach "$c"
    for n in $prs; do
      git -C $m fetch -q https://github.com/UniXNU/$d.git pull/$n/head:refs/remotes/up/pr$n
      git -C $m -c user.name=fuxi -c user.email=fuxi@localhost merge -q --no-edit refs/remotes/up/pr$n
    done
    git -C UniXNU update-index --cacheinfo 160000,$(git -C $m rev-parse HEAD),drivers/$d
    echo "$d gitlink -> $(git -C UniXNU ls-files -s drivers/$d | cut -c8-14) (UP1213_METAL=1: $c + PR $prs)"
  done
fi
# 12-14 (Claude): UP1214_PERF=1 merges AdrenoMetal PR 90 (Turnip ir3 shader cache: no sandbox-denied probe, disable cleanly)
# on top of UP1213_METAL, and moves ArmCpu to upstream main 071fc8e (3c6a409 SPIs round-robin to P-cores; armcpu-spi-cpu=0 = old routing).
if [ "${UP1214_PERF:-0}" = 1 ]; then
  m=UniXNU/drivers/AdrenoMetal
  git -C $m fetch -q https://github.com/UniXNU/AdrenoMetal.git pull/90/head:refs/remotes/up/pr90
  git -C $m -c user.name=fuxi -c user.email=fuxi@localhost merge -q --no-edit refs/remotes/up/pr90
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $m rev-parse HEAD),drivers/AdrenoMetal
  echo "AdrenoMetal gitlink -> $(git -C $m rev-parse --short HEAD) (UP1214_PERF: + PR 90)"
  r=UniXNU/drivers/RamBlock   # 12-15: + RamBlock PR 7 (4 MiB I/O limits, multi-stage readv when the store has it)
  [ "$(git -C $r rev-parse --is-shallow-repository)" = true ] && git -C $r fetch -q --unshallow https://github.com/UniXNU/RamBlock.git
  git -C $r fetch -q https://github.com/UniXNU/RamBlock.git pull/7/head:refs/remotes/up/pr7
  git -C $r -c user.name=fuxi -c user.email=fuxi@localhost merge -q --no-edit refs/remotes/up/pr7
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $r rev-parse HEAD),drivers/RamBlock
  echo "RamBlock gitlink -> $(git -C $r rev-parse --short HEAD) (UP1214_PERF: 6064725 + PR 7)"
  a=UniXNU/drivers/ArmCpu
  [ "$(git -C $a rev-parse --is-shallow-repository)" = true ] && git -C $a fetch -q --unshallow https://github.com/UniXNU/ArmCpu.git
  git -C $a fetch -q https://github.com/UniXNU/ArmCpu.git main:refs/remotes/up/main
  # main 071fc8e needs XNU idle hooks our core lacks (arm64_platform_idle_*_hook, sheng_system_sleeping): pick 3c6a409 only
  git -C $a reset -q --hard && git -C $a checkout -q --detach 7620b65
  git -C $a -c user.name=fuxi -c user.email=fuxi@localhost cherry-pick 3c6a409 >/dev/null
  git -C UniXNU update-index --cacheinfo 160000,$(git -C $a rev-parse HEAD),drivers/ArmCpu
  echo "ArmCpu gitlink -> $(git -C $a rev-parse --short HEAD) (UP1214_PERF: 7620b65 + 3c6a409)"
fi
# 12-15 (Claude): UP1215_STRIP=1 ports upstream 4e9ef64 (perf(macos): strip DEVELOPMENT debug tracking and UBSan) to the iOS 27
# profile: same xnu-12377 MASTER.arm64.bcm2837, so the patch applies as is (iotracking/iokitstats/lock_stats/iotrace/ubsan_minimal off).
if [ "${UP1215_STRIP:-0}" = 1 ]; then
  u=UniXNU; ip=$u/profiles/os/ios-27.0.1-24A446-v57ap
  git -C $u fetch -q https://github.com/UniXNU/UniXNU.git 4e9ef64e:refs/remotes/up/strip 2>/dev/null || git -C $u fetch -q https://github.com/UniXNU/UniXNU.git main:refs/remotes/up/main
  mkdir -p $ip/patches/xnu-12377
  rm -f $ip/patches/xnu-12377/ios-perf-strip-dev-overhead.patch; sed -i '' '/ios-perf-strip-dev-overhead/d' $ip/patches/xnu/series
  cp ~/ci/local-patches/ios-ubsan-off.patch $ip/patches/xnu-12377/   # 12-15: fuxi b3ddf35 already strips the rest of 4e9ef64; only UBSan left
  grep -q ios-ubsan-off $ip/patches/xnu/series || echo '../xnu-12377/ios-ubsan-off.patch' >> $ip/patches/xnu/series
  grep -q XNU_UBSAN_MINIMAL_RUNTIME $ip/configs/ios.config || echo 'CONFIG_XNU_UBSAN_MINIMAL_RUNTIME="DEBUG"' >> $ip/configs/ios.config
  grep -q XNU_UBSAN_MINIMAL_RUNTIME $u/scripts/build-xnu-4k-baseline.sh || sed -i '' 's/BUILD_LTO=0 BOUND_CHECKS=0 BUILD_WERROR=/BUILD_LTO=0 BOUND_CHECKS=0 ${XNU_UBSAN_MINIMAL_RUNTIME:+UBSAN_MINIMAL_RUNTIME="$XNU_UBSAN_MINIMAL_RUNTIME"} BUILD_WERROR=/' $u/scripts/build-xnu-4k-baseline.sh
  grep -c XNU_UBSAN_MINIMAL_RUNTIME $u/scripts/build-xnu-4k-baseline.sh | sed 's/^/UP1215_STRIP build script hooks: /'
  tail -1 $ip/patches/xnu/series
fi
if [ ! -d uefi-fuxi/.git ]; then git clone -q --recurse-submodules https://github.com/Mrioosts/uefi-fuxi.git uefi-fuxi; fi
git -C uefi-fuxi pull -q --ff-only && git -C uefi-fuxi submodule update -q --init --recursive
if [ ! -d QcaBluetooth/.git ]; then git clone -q https://github.com/UniXNU/QcaBluetooth.git QcaBluetooth; fi
if [ "${UP1213:-0}" = 1 ]; then git -C QcaBluetooth fetch -q origin main && git -C QcaBluetooth checkout -q 745fa87; else
git -C QcaBluetooth checkout -q a47409377c4f150fa8a92e5c6199a1c9bb376e2b
fi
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
  # APPSTORE=1: also sapd (App Store SAP signer) and its sapd-home assets, local only (12-12)
  [ -n "${APPSTORE:-}" ] && [ -f "$A/sapd" ] && [ -d "$A/sapd-home" ] && aid+=(--sapd-bin "$A/sapd" --sapd-home-dir "$A/sapd-home")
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
