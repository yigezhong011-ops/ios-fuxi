set -euo pipefail
# Claude 2026-11-28: btturbo exactly, only sheng-gpu-dcvs-min raised (default image has 5). Gemini 23:34: busy 4-26% but 1100-1900
# level changes; frames that land on a low level miss 16.7 ms. MIN=7 keeps the GPU at the top levels.
MIN=${MIN:-7}; BASE=boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img; OUT=boot-ci-grandslam-14p-8c2s3-475g-eph1-dcvs$MIN.img
T=/root/dcvs; rm -rf $T; mkdir -p $T/k $T/a
cd /mnt/e/DSH-Fuxi
python3 -I dump/wsl/img-get.py $BASE kernel.macho $T/k/kernel.macho >/dev/null
python3 -I dump/wsl/img-get.py $BASE kernel.macho.adt $T/k/kernel.macho.adt >/dev/null
python3 -I dump/wsl/img-get.py $BASE kernel.macho.gpuaddon $T/a/kernel.macho.gpuaddon >/dev/null
echo '{}' > $T/a/trust.json
python3 -I dump/wsl/make-ci-image.py $BASE $T/k $T/a $OUT "sheng-gpu-dcvs-min=$MIN" 2>&1 | tail -2
wc -c < /root/last-args.txt | sed 's/^/args len: /'
tr ' ' '\n' < /root/last-args.txt | grep -E 'dcvs|hwdt|turbo' | tr '\n' ' '; echo
sha256sum $OUT | cut -c1-8
