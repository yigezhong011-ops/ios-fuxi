set -euo pipefail
# Gemini 11-28 (bb13): fix audiomxd 'Empty powerlevels dictionary' crash by publishing ApplePPM CPMSSupported
# as an OSArray [7, 8] instead of an OSNumber (CPMS.framework treats any non-zero CFNumber as 0xffffffff!).
cd /root/fuxi/ci-new
BASE=${BASE:-1d185f8}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

cp /mnt/e/DSH-Fuxi/dump/gemini/fuxi-ppm-bb-only.py .github/fuxi/fuxi-ppm-bb-only.py
chmod +x .github/fuxi/fuxi-ppm-bb-only.py

git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb13: ApplePPM CPMSSupported OSArray [7,8] (fixes audiomxd Empty powerlevels crash)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
