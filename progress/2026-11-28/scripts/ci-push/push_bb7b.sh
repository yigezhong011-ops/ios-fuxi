set -euo pipefail
# Claude 11-28: bb7b = c71debc + Gemini's regenerated zzz-fuxi-bb-fw-mount.patch (16:37, git diff + apply --check)
cd /root/fuxi/ci-new
BASE=${BASE:-c71debc}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/zzz-fuxi-bb-fw-mount.patch > .github/fuxi/zzz-fuxi-bb-fw-mount.patch
head -5 .github/fuxi/zzz-fuxi-bb-fw-mount.patch | tail -1
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb7b: regenerated zzz-fuxi-bb-fw-mount.patch (git diff, correct hunk header)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
