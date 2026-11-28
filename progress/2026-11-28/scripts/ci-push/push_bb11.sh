set -euo pipefail
# Gemini 11-28 (bb11): enable sheng-cpufreq=4 dynamic per-domain CPU frequency governor
#   1. Switch device/package/CpuFreqProbe.cpp from k-ceb99ca (static mode 3 only) to .github/fuxi/CpuFreqProbe.cpp (mode 3 + mode 4 governor)
#   2. Drop fuxi-cpufreq-turbo-default.py (mode 4 uses non-turbo max 2016/2707/2956 MHz, cooler at idle & active)
#   3. Install .github/fuxi/sheng-cpu-idle.patch -> UniXNU/patches/xnu-10063-arm64e/zzz-sheng-cpu-idle.patch
#      (18-line read-only recount_processor_usage() getter required by mode 4; untouched under mode 3)
cd /root/fuxi/ci-new
BASE=${BASE:-2db70a5}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

W=.github/workflows/ios17-grandslam.yml
OLD1='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-ceb99ca/CpuFreqProbe.cpp" device/package/CpuFreqProbe.cpp'
NEW1='          # Gemini 11-28 (bb11): restore mode-4 dynamic governor CpuFreqProbe.cpp (sheng-cpufreq=4 scales down when idle)
          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/CpuFreqProbe.cpp" device/package/CpuFreqProbe.cpp'

OLD2='          # Gemini 11-28 (bb9): default CPU turbo=1 (A715 2803 / X3 3187 MHz, 0 boot-args bytes)
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-cpufreq-turbo-default.py" device device-ios17 UniXNU
'

OLD3='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/zzz-webkit-msgfilter.patch" UniXNU/patches/xnu-10063-arm64e/zzz-webkit-msgfilter.patch'
NEW3='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/zzz-webkit-msgfilter.patch" UniXNU/patches/xnu-10063-arm64e/zzz-webkit-msgfilter.patch
          # Gemini 11-28 (bb11): 18-line read-only recount_processor_usage() getter required by sheng-cpufreq=4
          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/sheng-cpu-idle.patch" UniXNU/patches/xnu-10063-arm64e/zzz-sheng-cpu-idle.patch'

python3 - "$W" "$OLD1" "$NEW1" "$OLD2" "$OLD3" "$NEW3" <<'EOF'
import sys
p, o1, n1, o2, o3, n3 = sys.argv[1:7]
s = open(p).read()
assert s.count(o1) == 1, f'o1={s.count(o1)}'
assert s.count(o2) == 1, f'o2={s.count(o2)}'
assert s.count(o3) == 1, f'o3={s.count(o3)}'
s = s.replace(o1, n1, 1).replace(o2, '', 1).replace(o3, n3, 1)
open(p, 'w').write(s)
EOF

grep -n 'CpuFreqProbe\|sheng-cpu-idle' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb11: enable sheng-cpufreq=4 dynamic CPU governor (CpuFreqProbe.cpp + read-only sheng-cpu-idle.patch)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
