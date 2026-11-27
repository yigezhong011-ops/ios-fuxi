set -euo pipefail
# Claude 2026-11-27: baseband from Kerfand ceb99ca verbatim (port-ceb-baseband.py), gated by fuxi-modem / coachz-baseband (default off).
cd /root/fuxi/ci-new
BASE=${BASE:-4262205}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
cp /mnt/e/DSH-Fuxi/dump/wsl/port-ceb-baseband.py .github/fuxi/port-ceb-baseband.py
W=.github/workflows/ios17-grandslam.yml
A='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-ceb99ca/CpuFreqProbe.cpp" device/package/CpuFreqProbe.cpp'
[ "$(grep -cF "$A" $W)" = "1" ]
python3 - "$W" "$A" <<'EOF'
import sys
p, a = sys.argv[1], sys.argv[2]
s = open(p).read()
s = s.replace(a + '\n', a + '\n' + '          # 2b2) Kerfand ceb99ca baseband (FuxiModem*, modem GLINK/QRTR, IPA, COACHZ bridge), verbatim; fuxi-modem=15 coachz-baseband=1\n'
              '          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/port-ceb-baseband.py"\n', 1)
open(p, 'w').write(s)
EOF
grep -n -A3 'k-ceb99ca/CpuFreqProbe' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: baseband from Kerfand ceb99ca verbatim (FuxiModemProbe/RMTFS/TFTP, modem GLINK/QRTR, IPA, COACHZ bridge; fuxi-modem=15 coachz-baseband=1)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
