set -euo pipefail
# Claude 2026-11-27: btturbo + kernel aca6057 (CI 45964452368: turbo + baseband code (off without fuxi-modem) + bark) + the CI's own
# GPU addon (AdrenoMetal b25e48e + scanout_scale + upstream 6245fea pacing). Only the Metal plugin changes vs btturbo's addon.
RUN=45964452368; OUT=boot-ci-grandslam-14p-8c2s3-475g-eph1-pacing.img
cd /mnt/e/DSH-Fuxi; python3 -I dump/gemini/wait_download_ci.py $RUN 2>&1 | tail -1
D=/mnt/e/DSH-Fuxi/ci-out/r$RUN/unixnu-fuxi-ios17-kernel; cd $D
[ -f ios17-kernel.tgz ] || age -d -i /mnt/e/DSH-Fuxi/keys/age-ci.key -o ios17-kernel.tgz ios17-kernel.tgz.age
[ -f ios17-gpuaddon.tgz ] || age -d -i /mnt/e/DSH-Fuxi/keys/age-ci.key -o ios17-gpuaddon.tgz ios17-gpuaddon.tgz.age
rm -rf x ga && mkdir x ga && tar -xzf ios17-kernel.tgz -C x && tar -xzf ios17-gpuaddon.tgz -C ga
ls ga
K=$(find $PWD/x -name kernel.macho | head -1); A=$(dirname $(find $PWD/ga -name kernel.macho.gpuaddon | head -1))
ls $A
T=/root/pacing; rm -rf $T; mkdir -p $T/k; cp $K $T/k/kernel.macho
cd /mnt/e/DSH-Fuxi
python3 -I dump/wsl/img-get.py boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img kernel.macho.adt $T/k/kernel.macho.adt >/dev/null
strings -a $T/k/kernel.macho.adt | grep -c 'bluetoothd,49c948' | sed 's/^/bt fixup in adt: /'
python3 -I /mnt/c/Users/<user>/AppData/Local/Temp/claude/<session>/scratchpad/addon-cmp.py /root/a1179q/a/kernel.macho.gpuaddon $A/kernel.macho.gpuaddon | grep -E 'NativeAdrenoMetal |libvulkan|adrenoprobed|bluetoothd.plist'
# only the Metal plugin bundle from the CI; everything else (libvulkan, adrenoprobed, bluetoothd.plist...) stays btturbo's
mkdir -p $T/a; python3 -I dump/wsl/addon-swap.py /root/a1179q/a/kernel.macho.gpuaddon $A/kernel.macho.gpuaddon $T/a/kernel.macho.gpuaddon addons/NativeAdrenoMetal.bundle/
cp $A/trust.json $T/a/trust.json
python3 -I dump/wsl/make-ci-image.py boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img $T/k $T/a $OUT "" 2>&1 | tail -3
wc -c < /root/last-args.txt | sed 's/^/args len: /'
sha256sum $OUT | cut -c1-8
