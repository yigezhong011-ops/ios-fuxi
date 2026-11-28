set -euo pipefail
# Gemini 11-28 (bb8): add fuxi-bb-post-online.py to ios17-grandslam.yml (after fuxi-ppm-bb-only.py)
# Sends NAS 0x33 (roaming any) + DMS ONLINE (0x2e=0) 12 s after SAHARA's post-boot low-power handshake.
cd /root/fuxi/ci-new
BASE=${BASE:-c44e11d}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/fuxi-bb-post-online.py > .github/fuxi/fuxi-bb-post-online.py
python3 -c "import ast; ast.parse(open('.github/fuxi/fuxi-bb-post-online.py').read())"

W=.github/workflows/ios17-grandslam.yml
ANCHOR='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-ppm-bb-only.py" device device-ios17 UniXNU'
ADD='          # Gemini 11-28: post-SAHARA NAS 0x33 (roaming any) + DMS ONLINE (+12 s after low-power handshake)
          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-bb-post-online.py" device device-ios17 UniXNU'
[ "$(grep -cxF "$ANCHOR" $W)" = "1" ]
python3 - "$W" "$ANCHOR" "$ADD" <<'EOF'
import sys
p, a, add = sys.argv[1:4]
s = open(p).read()
assert s.count(a) == 1
open(p, 'w').write(s.replace(a, a + '\n' + add, 1))
EOF

grep -n -C 2 'fuxi-bb-post-online' $W
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb8: post-SAHARA NAS 0x33 (roaming any) + DMS ONLINE (+12 s after LPM handshake)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
