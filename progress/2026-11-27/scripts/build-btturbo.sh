set -euo pipefail
# Claude 2026-11-27: a1179bt (boot_b) + kernel 4262205 (CI 45958468205: bark + Kerfand turbo CpuFreqProbe) + sheng-cpufreq-turbo=1 fuxi-hwdt-bark=1.
# Args are ~997 chars: drop sheng-audio (audio not working here) and offline-legacy-cpu-present? no - only sheng-audio; check length below.
cd /mnt/e/DSH-Fuxi; python3 -I dump/gemini/wait_download_ci.py 45958468205 2>&1 | tail -1
cd /mnt/e/DSH-Fuxi/ci-out/r45958468205/unixnu-fuxi-ios17-kernel
[ -f ios17-kernel.tgz ] || age -d -i /mnt/e/DSH-Fuxi/keys/age-ci.key -o ios17-kernel.tgz ios17-kernel.tgz.age
rm -rf x && mkdir x && tar -xzf ios17-kernel.tgz -C x
K=$(find $PWD/x -name kernel.macho | head -1)
strings -a $K | grep -c 'sheng-cpufreq-turbo' | sed 's/^/turbo strings: /'
strings -a $K | grep -c 'FUXI HWDT BARK' | sed 's/^/bark strings: /'
T=/root/btturbo; rm -rf $T; mkdir -p $T/k; cp $K $T/k/kernel.macho
cd /mnt/e/DSH-Fuxi
# the ADT carries the text fixups (bluetoothd 49c948 lives only in a1179bt's): take it from the base image, not /root/a1179q
python3 -I dump/wsl/img-get.py boot-ci-grandslam-14p-8c2s3-475g-eph1-a1179bt.img kernel.macho.adt $T/k/kernel.macho.adt >/dev/null
strings -a $T/k/kernel.macho.adt | grep -c 'bluetoothd,49c948' | sed 's/^/bt fixup in adt: /'
python3 -I dump/wsl/make-ci-image.py boot-ci-grandslam-14p-8c2s3-475g-eph1-a1179bt.img $T/k /root/a1179q/a boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img "${EXTRA:-~fuxi-oslog sheng-cpufreq-turbo=1}" 2>&1 | tail -1
wc -c < /root/last-args.txt | sed 's/^/args len: /'
tr ' ' '\n' < /root/last-args.txt | grep -E 'hwdt|turbo|audio|cpufreq' | tr '\n' ' '; echo
sha256sum boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img | cut -c1-8
