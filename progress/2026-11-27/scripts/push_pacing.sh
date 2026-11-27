set -euo pipefail
# Claude 2026-11-27: AdrenoMetal pacing from upstream perf/macos-render-server-pacing 6245fea (Gemini's cut onto b25e48e: thread
# policy adoption + setBytes batching; RO-import part left out, it needs tu_darwin_* hooks our Turnip lacks).
cd /root/fuxi/ci-new
BASE=${BASE:-0148a25}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
cp /mnt/e/DSH-Fuxi/dump/gemini/adrenometal-pacing-6245fea-on-b25e48e.patch .github/fuxi/adrenometal-pacing-6245fea.patch
W=.github/workflows/ios17-grandslam.yml
A='          git -C UniXNU/drivers/AdrenoMetal -c user.name=ci -c user.email=ci@localhost commit -q -m "fuxi: Kerfand 82e scanout_scale"'
[ "$(grep -cF "$A" $W)" = "1" ]
python3 - "$W" "$A" <<'EOF'
import sys
p, a = sys.argv[1], sys.argv[2]
s = open(p).read()
s = s.replace(a + '\n', a + '\n'
  '          # upstream 6245fea pacing (WindowServer-like thread policy + setBytes batching), Gemini cut onto b25e48e (claude 11-27)\n'
  '          git -C UniXNU/drivers/AdrenoMetal apply --index "$GITHUB_WORKSPACE/ci-self/.github/fuxi/adrenometal-pacing-6245fea.patch"\n'
  '          git -C UniXNU/drivers/AdrenoMetal -c user.name=ci -c user.email=ci@localhost commit -q -m "fuxi: upstream 6245fea pacing"\n', 1)
open(p, 'w').write(s)
EOF
grep -n -B1 -A3 'Kerfand 82e scanout_scale"' $W | cut -c1-160
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: AdrenoMetal pacing from upstream 6245fea (thread policy + setBytes batching)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
