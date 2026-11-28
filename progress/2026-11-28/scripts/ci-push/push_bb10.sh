set -euo pipefail
# Gemini 11-28 (bb10):
#   1. fuxi-touch-keepalive.py: FTM5 idle 20 s -> re-issue fts_start_sensing (+ fts_reset on error)
#   2. fuxi-battery-10s.py: ShengBattery kRefreshMs 60000 -> 10000 (10 s refresh)
cd /root/fuxi/ci-new
BASE=${BASE:-c030e6c}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

for f in fuxi-touch-keepalive.py fuxi-battery-10s.py; do
    tr -d '\r' < "/mnt/e/DSH-Fuxi/dump/gemini/$f" > ".github/fuxi/$f"
    python3 -c "import ast; ast.parse(open('.github/fuxi/$f').read())"
done

W=.github/workflows/ios17-grandslam.yml
ANCHOR='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-cpufreq-turbo-default.py" device device-ios17 UniXNU'
ADD='          # Gemini 11-28 (bb10): FTM5 touch keepalive (20 s idle -> fts_start_sensing) + battery 10 s refresh
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-touch-keepalive.py" device device-ios17 UniXNU
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-battery-10s.py" device device-ios17 UniXNU'
[ "$(grep -cxF "$ANCHOR" $W)" = "1" ]
python3 - "$W" "$ANCHOR" "$ADD" <<'EOF'
import sys
p, a, add = sys.argv[1:4]
s = open(p).read()
assert s.count(a) == 1
open(p, 'w').write(s.replace(a, a + '\n' + add, 1))
EOF

grep -n 'fuxi-touch-keepalive\|fuxi-battery-10s' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb10: FTM5 touch 20s idle keepalive (fts_start_sensing) + ShengBattery 10s refresh"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
