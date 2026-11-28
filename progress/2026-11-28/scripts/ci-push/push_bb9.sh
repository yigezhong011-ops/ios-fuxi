set -euo pipefail
# Gemini 11-28 (bb9):
#   1. fuxi-modem-quiet.py: silence 1 Hz ~65-line/s baseband UART storm (default quiet, fuxi-modem-quiet=0 verbose)
#      + read SMEM crash reason immediately when gOwner.fatal becomes 1 (was missed in bb8nd because idle check ran at 21 s)
#   2. fuxi-bb-post-online.py: bump post-SAHARA ONLINE delay +12 s -> +20 s (avoid CommCenter initial 65-client burst)
#   3. fuxi-cpufreq-turbo-default.py: default gTurbo=1 -> A715 2803 / X3 3187 MHz (+231 MHz, 0 boot-args bytes)
#   4. zzz-webkit-msgfilter.patch: Kerfand 2a1c720 Safari WebContent Mach msgfilter fix
#   5. FuxiHwdt.inc.c: TIMER_CALL_SYS_CRITICAL | TIMER_CALL_LOCAL + thread_bind(cpu_to_processor(0))
cd /root/fuxi/ci-new
BASE=${BASE:-9bd8836}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

for f in fuxi-modem-quiet.py fuxi-bb-post-online.py fuxi-cpufreq-turbo-default.py; do
    tr -d '\r' < "/mnt/e/DSH-Fuxi/dump/gemini/$f" > ".github/fuxi/$f"
    python3 -c "import ast; ast.parse(open('.github/fuxi/$f').read())"
done
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/zzz-webkit-msgfilter.patch > .github/fuxi/zzz-webkit-msgfilter.patch
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/FuxiHwdt.inc.c > .github/fuxi/FuxiHwdt.inc.c

W=.github/workflows/ios17-grandslam.yml
A1='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-bb-post-online.py" device device-ios17 UniXNU'
ADD1='          # Gemini 11-28 (bb9): quiet 1 Hz baseband UART spam + read SMEM crash reason on fatal=1
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-modem-quiet.py" device device-ios17 UniXNU
          # Gemini 11-28 (bb9): default CPU turbo=1 (A715 2803 / X3 3187 MHz, 0 boot-args bytes)
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-cpufreq-turbo-default.py" device device-ios17 UniXNU'

A2='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-patch-bb-fw-mount.py" UniXNU/patches/xnu-10063-arm64e/ios17-zaudio-hal-mount.patch'
ADD2='          # Gemini 11-28 (bb9): Kerfand 2a1c720 Safari WebContent Mach message filter fix
          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/zzz-webkit-msgfilter.patch" UniXNU/patches/xnu-10063-arm64e/zzz-webkit-msgfilter.patch'

python3 - "$W" "$A1" "$ADD1" "$A2" "$ADD2" <<'EOF'
import sys
p, a1, add1, a2, add2 = sys.argv[1:6]
s = open(p).read()
assert s.count(a1) == 1, f'A1 count={s.count(a1)}'
assert s.count(a2) == 1, f'A2 count={s.count(a2)}'
s = s.replace(a1, a1 + '\n' + add1, 1).replace(a2, a2 + '\n' + add2, 1)
open(p, 'w').write(s)
EOF

grep -n 'fuxi-modem-quiet\|fuxi-cpufreq-turbo-default\|zzz-webkit-msgfilter' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb9: modem-quiet + fatal=1 SMEM crash reason + post-online +20s + CPU turbo default + webkit-msgfilter + hwdt CPU0"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
