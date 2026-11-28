set -euo pipefail
# Gemini 11-28 (bb12): fix WDA Set Data Format (CBQ_MAX_CLIENTS 64->128) + parse/forward type=4 NAS 0x24/0x51 indications
cd /root/fuxi/ci-new
BASE=${BASE:-ba88c33}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

cp /mnt/e/DSH-Fuxi/dump/gemini/fuxi-bb-data-and-ind.py .github/fuxi/fuxi-bb-data-and-ind.py
chmod +x .github/fuxi/fuxi-bb-data-and-ind.py

W=.github/workflows/ios17-grandslam.yml
OLD='          # Gemini 11-28 (bb9): quiet 1 Hz baseband UART spam + read SMEM crash reason on fatal=1
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-modem-quiet.py" device device-ios17 UniXNU'
NEW='          # Gemini 11-28 (bb9): quiet 1 Hz baseband UART spam + read SMEM crash reason on fatal=1
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-modem-quiet.py" device device-ios17 UniXNU
          # Gemini 11-28 (bb12): CBQ_MAX_CLIENTS 64->128 (fixes WDA data-port client alloc) + handle type=4 NAS 0x24/0x51 indications
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-bb-data-and-ind.py" device device-ios17 UniXNU'

python3 - "$W" "$OLD" "$NEW" <<'EOF'
import sys
p, o, n = sys.argv[1:4]
s = open(p).read()
assert s.count(o) == 1, f'anchor count={s.count(o)}'
open(p, 'w').write(s.replace(o, n, 1))
EOF

grep -n 'fuxi-bb-data-and-ind' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb12: CBQ_MAX_CLIENTS 128 (WDA data port) + handle type=4 NAS 0x24/0x51 indications"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
