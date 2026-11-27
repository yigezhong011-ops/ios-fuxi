set -euo pipefail
# Claude 2026-11-27: port Kerfand ceb99ca CpuFreqProbe.cpp verbatim (sheng-cpufreq-turbo=1: X3 3187 MHz, "smooth UI" in their S18b/S19a evidence)
cd /root/fuxi/ci-new
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "cdc0b4f" ] || { echo "HEAD is not cdc0b4f: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
git -C /root/fuxi/up/kerfand show ceb99ca:package/CpuFreqProbe.cpp > .github/fuxi/k-ceb99ca/CpuFreqProbe.cpp
W=.github/workflows/ios17-grandslam.yml
A='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-ceb99ca/FuxiBluetooth.cpp" device/package/FuxiBluetooth.cpp'
[ "$(grep -cF "$A" $W)" = "1" ]
python3 - "$W" "$A" <<'EOF'
import sys
p, a = sys.argv[1], sys.argv[2]
s = open(p).read()
s = s.replace(a + '\n', a + '\n' + '          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-ceb99ca/CpuFreqProbe.cpp" device/package/CpuFreqProbe.cpp\n', 1)
open(p, 'w').write(s)
EOF
grep -n 'k-ceb99ca' $W
[ -f /root/fuxi/up/kerfand/.git/HEAD ] && git -C /root/fuxi/up/kerfand show f0ae963:device/package/CpuFreqProbe.cpp | diff - .github/fuxi/k-ceb99ca/CpuFreqProbe.cpp | head -20 || true
git diff --stat; git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: CpuFreqProbe from Kerfand ceb99ca (sheng-cpufreq-turbo=1 allows the turbo LUT rows: X3 3187 MHz)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard cdc0b4f; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
