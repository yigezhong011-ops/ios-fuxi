set -euo pipefail
# Claude 2026-11-28: GPU + baseband + Wi-Fi in one test image, user 11-28 "GPU修复和基带Wi-Fi一起进行".
#  kernel  = CI $RUN (758cf0f: bbsel kernel + fuxi-mg-wipe + zz-vmm-hide)
#  ADT     = btturbo's ADT + Kerfand --baseband edits (dump/wsl/adt-baseband.py)
#  addon   = btturbo's addon with only NativeAdrenoMetal.bundle from CI (fuxi-metal-early + upstream #74)
#  args    = + fuxi-mg-wipe=1 fuxi-vmm-hide=1 sheng-bb-online=0 fuxi-metal-early=2 fuxi-modem=15 (EXTRA overrides)
RUN=${RUN:-46086686572}; OUT=${OUT:-boot-ci-grandslam-14p-8c2s3-475g-eph1-all3.img}
BASE=${BASE:-boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img}
EXTRA=${EXTRA:-~fuxi-oslog ~sheng-audio sheng-cpufreq-turbo=1 fuxi-modem=15 sheng-bb-online=0 fuxi-mg-wipe=1 fuxi-vmm-hide=1 fuxi-metal-early=2}
NOBB=${NOBB:-0}   # 1 = keep btturbo's ADT (no /baseband node)
cd /mnt/e/DSH-Fuxi; [ "${SKIPDL:-0}" = "1" ] || python3 -I dump/gemini/wait_download_ci.py $RUN 2>&1 | tail -1
D=/mnt/e/DSH-Fuxi/ci-out/r$RUN/unixnu-fuxi-ios17-kernel; cd $D
for t in ios17-kernel ios17-gpuaddon; do [ -f $t.tgz ] || age -d -i /mnt/e/DSH-Fuxi/keys/age-ci.key -o $t.tgz $t.tgz.age; done
rm -rf x ga && mkdir x ga && tar -xzf ios17-kernel.tgz -C x && tar -xzf ios17-gpuaddon.tgz -C ga
K=$(find $PWD/x -name kernel.macho | head -1); A=$(dirname $(find $PWD/ga -name kernel.macho.gpuaddon | head -1))
for s in fuxi-mg-wipe fuxi-vmm-hide sheng-bb-online 'COACHZ baseband'; do echo "kernel $s: $(strings -a $K | grep -c "$s")"; done
T=/root/all3; rm -rf $T; mkdir -p $T/k $T/a; cp $K $T/k/kernel.macho
cd /mnt/e/DSH-Fuxi
# OLDK=1: keep the base image's kernel (11-28: CI 46086686572 kernel panicked, zalloc with interrupts disabled)
if [ "${OLDK:-0}" = "1" ]; then python3 -I dump/wsl/img-get.py $BASE kernel.macho $T/k/kernel.macho >/dev/null; echo "kernel: base image's"; fi
python3 -I dump/wsl/img-get.py $BASE kernel.macho.adt $T/base.adt >/dev/null
if [ "$NOBB" = "1" ]; then cp $T/base.adt $T/k/kernel.macho.adt; else python3 -I dump/wsl/adt-baseband.py $T/base.adt $T/k/kernel.macho.adt; fi
# AMPCT=1 (Gemini 11-28): Kerfand make-fuxi-adt.py --cluster-types (E/P cluster-type), needed by the zz-amp-edge kernel
if [ "${AMPCT:-0}" = "1" ]; then tr -d '\r' < dump/gemini/adt-cluster-types.py > $T/act.py; python3 -I $T/act.py $T/k/kernel.macho.adt $T/k/kernel.macho.adt | tail -1; fi
# FIXUP='dsc,off,old,new ...' (11-28): appended to /chosen/text-fixups (e.g. Gemini's D73 -> Mav16 libTelephonyUtil fixup)
if [ -n "${FIXUP:-}" ]; then cp $T/k/kernel.macho.adt $T/pre-fix.adt; tr -d '\r' < dump/wsl/adt-addfix.py > $T/af.py; python3 -I $T/af.py $T/pre-fix.adt $T/k $FIXUP | tail -2; fi
strings -a $T/k/kernel.macho.adt | grep -c 'bluetoothd,49c948' | sed 's/^/bt fixup in adt: /'
python3 -I dump/wsl/img-get.py $BASE kernel.macho.gpuaddon $T/base.gpuaddon >/dev/null
if [ "${SWAPGPU:-1}" = "1" ]; then
  python3 -I dump/wsl/addon-swap.py $T/base.gpuaddon $A/kernel.macho.gpuaddon $T/a/kernel.macho.gpuaddon addons/NativeAdrenoMetal.bundle/
else cp $T/base.gpuaddon $T/a/kernel.macho.gpuaddon; echo "addon: btturbo's, unchanged"; fi
strings -a $T/a/kernel.macho.gpuaddon | { grep -c 'fuxi-metal-early' || true; } | sed 's/^/early in addon (compressed, 0 is normal): /'
cp $A/trust.json $T/a/trust.json
python3 -I dump/wsl/make-ci-image.py $BASE $T/k $T/a $OUT "$EXTRA" 2>&1 | tail -2
wc -c < /root/last-args.txt | sed 's/^/args len: /'
tr ' ' '\n' < /root/last-args.txt | grep -E 'hwdt|modem|bb-online|mg-wipe|vmm-hide|metal-early|turbo' | tr '\n' ' '; echo
sha256sum $OUT | cut -c1-8
