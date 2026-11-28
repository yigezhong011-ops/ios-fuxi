set -euo pipefail
# Gemini 11-28 (bb7c): replace standalone zzz-fuxi-bb-fw-mount.patch with fuxi-patch-bb-fw-mount.py
# patching ios17-zaudio-hal-mount.patch inline so build-xnu-4k-baseline.sh pass 2 `git apply --reverse --check`
# succeeds on ios17-zaudio-hal-mount.patch!
cd /root/fuxi/ci-new
BASE=${BASE:-35764e4}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

git rm -q .github/fuxi/zzz-fuxi-bb-fw-mount.patch
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/fuxi-patch-bb-fw-mount.py > .github/fuxi/fuxi-patch-bb-fw-mount.py
python3 -c "import ast; ast.parse(open('.github/fuxi/fuxi-patch-bb-fw-mount.py').read())"

W=.github/workflows/ios17-grandslam.yml
OLD='          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/zzz-fuxi-bb-fw-mount.patch" UniXNU/patches/xnu-10063-arm64e/zzz-fuxi-bb-fw-mount.patch'
NEW='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-patch-bb-fw-mount.py" UniXNU/patches/xnu-10063-arm64e/ios17-zaudio-hal-mount.patch'
[ "$(grep -cxF "$OLD" $W)" = "1" ]
python3 - "$W" "$OLD" "$NEW" <<'EOF'
import sys
p, o, n = sys.argv[1:4]
s = open(p).read()
assert s.count(o) == 1
open(p, 'w').write(s.replace(o, n, 1))
EOF

grep -n 'fuxi-patch-bb-fw-mount' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb7c: inline Mav16 fw mounts into ios17-zaudio-hal-mount.patch (fix xnu pass-2 reverse-check)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
