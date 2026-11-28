set -euo pipefail
# Claude 2026-11-28: Wi-Fi Settings row - opi5plus MobileGestalt cache wipe, gated by fuxi-mg-wipe=1 (one-off boot).
cd /root/fuxi/ci-new
BASE=${BASE:-404620e}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/wsl/port-mg-wipe.py > .github/fuxi/port-mg-wipe.py
W=.github/workflows/ios17-grandslam.yml
A='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/port-migrate-once.py" \'
[ "$(grep -cF "$A" $W)" = "1" ]
python3 - "$W" "$A" <<'EOF'
import sys
p, a = sys.argv[1], sys.argv[2]
s = open(p).read()
old = a + '\n            device/patches/xnu/zzy-staged-system-apps.patch\n'
assert s.count(old) == 1
s = s.replace(old, old +
  '          # 2c) Wi-Fi Settings row: opi5plus MobileGestalt cache wipe, only with fuxi-mg-wipe=1 (claude 11-28)\n'
  '          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/port-mg-wipe.py" \\\n'
  '            device/patches/xnu/zzy-staged-system-apps.patch\n', 1)
open(p, 'w').write(s)
EOF
grep -n -A6 'port-migrate-once.py" ' $W | cut -c1-160
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: Wi-Fi Settings row - opi5plus MobileGestalt cache wipe (fuxi-mg-wipe=1 only); Data rebuilt without Wi-Fi cached wifi=false"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
