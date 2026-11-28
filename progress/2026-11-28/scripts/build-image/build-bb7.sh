set -uo pipefail
# Claude 11-28: bb7 = CI 46120325612 (c71debc: Mav16 fw union-mount, ADT sheng-disable-jobs, ApplePPM bit 7) + bb6 args/ADT
#   + ADT /chosen/sheng-disable-jobs (7 storm daemons + coreduetd) + Mav16 firmware seeded through the gpuaddon (Gemini 16:13).
cd /mnt/e/DSH-Fuxi
export RUN=46124494531
E='~fuxi-oslog ~sheng-audio ~sheng-cpufreq-turbo ~fuxi-buttons ~sheng-gpu-dcvs-min fuxi-modem=15 sheng-bb-online=0 sheng-disable-watchdogd=1 fuxi-mg-wipe=1 fuxi-hwdt=32'
BBMODEL=D73AP FIXUP='dyld_shared_cache_arm64e.07,4c3a508,cb0140f9,0b050014' SWAPGPU=1 \
OUT=boot-ci-grandslam-14p-8c2s3-475g-eph1-bb7-raw.img EXTRA="$E" bash dump/wsl/build-all3.sh 2>&1 | grep -v ^ARTIFACT | tail -3
T=/root/all3
J=com.apple.locationd,com.apple.identityservicesd,com.apple.gamed,com.apple.passd,com.apple.liveactivitiesd,com.apple.watchlistd,com.apple.privacyaccountingd,com.apple.coreduetd
tr -d '\r' < dump/gemini/adt-disable-jobs.py > $T/adj.py; python3 -I $T/adj.py $T/k/kernel.macho.adt $T/k/kernel.macho.adt "$J" | tail -1
tr -d '\r' < dump/gemini/addon-add-mav16.py > $T/aam.py; python3 -I $T/aam.py $T/a/kernel.macho.gpuaddon $T/a/kernel.macho.gpuaddon fw-mav16/Mav16 | tail -2
python3 -I dump/wsl/make-ci-image.py boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img $T/k $T/a boot-ci-grandslam-14p-8c2s3-475g-eph1-bb7.img "$E" 2>&1 | tail -2
wc -c < /root/last-args.txt | sed 's/^/args len: /'
echo "bb7 required: $(tr ' ' '\n' < /root/last-args.txt | grep -c -x -e dk=0 -e use_contiguous_hint=0 -e sheng-disable-watchdogd=1)"
ls -la boot-ci-grandslam-14p-8c2s3-475g-eph1-bb7.img; sha256sum boot-ci-grandslam-14p-8c2s3-475g-eph1-bb7.img | cut -c1-8
