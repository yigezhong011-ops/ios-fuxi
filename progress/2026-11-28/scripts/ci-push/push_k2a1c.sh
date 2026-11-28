set -euo pipefail
# Claude 2026-11-28: Kerfand 2a1c720 (2026-11-28 snapshot), verbatim pieces:
#  - coachz_baseband.cpp from 2a1c720 (ApplePPM stand-in for CPMS, SIM D24/D25/D27) via port-ceb-baseband.py NEWER
#  - zz-vmm-hide.patch from 2a1c720 (on by default with fuxi-modem)
#  - zz-amp-edge / zz-amp-esteal / zz-amp-pcluster (AMP scheduling, smoothness)
cd /root/fuxi/ci-new
BASE=${BASE:-e5e6375}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
R=https://raw.githubusercontent.com/Kerfand/UniXNU-Fuxi-Arm64e-iOS17/2a1c720
K=.github/fuxi/k-2a1c720; mkdir -p $K
for p in zz-vmm-hide zz-amp-edge zz-amp-esteal zz-amp-pcluster; do
  curl -sf -o $K/$p.patch $R/base/patches/xnu-10063-arm64e/$p.patch; echo "$p $(wc -l < $K/$p.patch) lines"
done
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/wsl/port-ceb-baseband.py > .github/fuxi/port-ceb-baseband.py
grep -c "K28 = '2a1c720'" .github/fuxi/port-ceb-baseband.py
W=.github/workflows/ios17-grandslam.yml
A='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-ceb99ca/zz-vmm-hide.patch" UniXNU/patches/xnu-10063-arm64e/zz-vmm-hide.patch'
[ "$(grep -cxF "$A" $W)" = "1" ]
python3 - "$W" "$A" <<'EOF'
import sys
p, a = sys.argv[1], sys.argv[2]
s = open(p).read()
s = s.replace(a + '\n',
  '          # Claude 11-28: Kerfand 2a1c720 verbatim: vmm-hide on with fuxi-modem, AMP scheduling patches\n'
  '          for x in zz-vmm-hide zz-amp-edge zz-amp-esteal zz-amp-pcluster; do cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-2a1c720/$x.patch" UniXNU/patches/xnu-10063-arm64e/$x.patch; done\n', 1)
open(p, 'w').write(s)
EOF
grep -n 'k-2a1c720' $W | cut -c1-170
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: Kerfand 2a1c720 verbatim: coachz_baseband (ApplePPM stand-in for CPMS, SIM fixes), vmm-hide with fuxi-modem, AMP scheduling patches"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
