set -euo pipefail
# Claude 2026-11-27: A/B for the pacing hang: btturbo's own kernel + ADT, only the Metal plugin from CI 45964452368 (6245fea pacing).
RUN=45964452368; OUT=boot-ci-grandslam-14p-8c2s3-475g-eph1-pacing2.img; BASE=boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img
A=$(dirname $(find /mnt/e/DSH-Fuxi/ci-out/r$RUN/unixnu-fuxi-ios17-kernel/ga -name kernel.macho.gpuaddon | head -1))
T=/root/pacing2; rm -rf $T; mkdir -p $T/k $T/a
cd /mnt/e/DSH-Fuxi
python3 -I dump/wsl/img-get.py $BASE kernel.macho $T/k/kernel.macho >/dev/null
python3 -I dump/wsl/img-get.py $BASE kernel.macho.adt $T/k/kernel.macho.adt >/dev/null
strings -a $T/k/kernel.macho | grep -c sheng-cpufreq-turbo | sed 's/^/turbo strings in kernel: /'
strings -a $T/k/kernel.macho.adt | grep -c 'bluetoothd,49c948' | sed 's/^/bt fixup in adt: /'
python3 -I dump/wsl/addon-swap.py /root/a1179q/a/kernel.macho.gpuaddon $A/kernel.macho.gpuaddon $T/a/kernel.macho.gpuaddon addons/NativeAdrenoMetal.bundle/
cp $A/trust.json $T/a/trust.json
python3 -I dump/wsl/make-ci-image.py $BASE $T/k $T/a $OUT "" 2>&1 | tail -3
wc -c < /root/last-args.txt | sed 's/^/args len: /'
tr ' ' '\n' < /root/last-args.txt | grep -c 'fuxi-hwdt=20' | sed 's/^/hwdt arg: /'
sha256sum $OUT | cut -c1-8
