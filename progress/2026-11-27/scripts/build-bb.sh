set -euo pipefail
# Claude 2026-11-27: a1179bt + kernel 0148a25 (CI 45960241265: ceb99ca baseband + turbo + bark) + fuxi-modem=15 + turbo.
RUN=${RUN:-45960241265}; OUT=${OUT:-boot-ci-grandslam-14p-8c2s3-475g-eph1-bb15.img}
cd /mnt/e/DSH-Fuxi; python3 -I dump/gemini/wait_download_ci.py $RUN 2>&1 | tail -1
cd /mnt/e/DSH-Fuxi/ci-out/r$RUN/unixnu-fuxi-ios17-kernel
[ -f ios17-kernel.tgz ] || age -d -i /mnt/e/DSH-Fuxi/keys/age-ci.key -o ios17-kernel.tgz ios17-kernel.tgz.age
rm -rf x && mkdir x && tar -xzf ios17-kernel.tgz -C x
K=$(find $PWD/x -name kernel.macho | head -1)
for s in native_fuxi_modem_probe 'COACHZ baseband' FUXI_UIM sheng-cpufreq-turbo; do echo "$s: $(strings -a $K | grep -c "$s")"; done
T=/root/bb; rm -rf $T; mkdir -p $T/k; cp $K $T/k/kernel.macho
cd /mnt/e/DSH-Fuxi
python3 -I dump/wsl/img-get.py ${BASEIMG:-boot-ci-grandslam-14p-8c2s3-475g-eph1-a1179bt.img} kernel.macho.adt $T/k/kernel.macho.adt >/dev/null
strings -a $T/k/kernel.macho.adt | grep -c 'bluetoothd,49c948' | sed 's/^/bt fixup in adt: /'
python3 -I dump/wsl/make-ci-image.py ${BASEIMG:-boot-ci-grandslam-14p-8c2s3-475g-eph1-a1179bt.img} $T/k /root/a1179q/a $OUT "${EXTRA:-~fuxi-oslog ~sheng-audio sheng-cpufreq-turbo=1 fuxi-modem=15}" 2>&1 | tail -1
wc -c < /root/last-args.txt | sed 's/^/args len: /'
tr ' ' '\n' < /root/last-args.txt | grep -E 'modem|turbo|audio|coachz' | tr '\n' ' '; echo
sha256sum $OUT | cut -c1-8
