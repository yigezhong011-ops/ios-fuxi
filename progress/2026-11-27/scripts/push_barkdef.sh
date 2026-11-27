set -euo pipefail
# Claude 2026-11-27: bark on by default whenever fuxi-hwdt is armed (fuxi-hwdt-bark=0 turns it off). Args are at 995/1000, so the
# boot arg does not fit the daily image; the btturbo idle hang (16 min, 3 times) needs the per-core state the bark prints.
cd /root/fuxi/ci-new
BASE=${BASE:-557e9b4}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
F=.github/fuxi/FuxiHwdt.inc.c
[ "$(grep -c '^static unsigned fuxi_hwdt_bark;$' $F)" = "1" ]
sed -i 's|^static unsigned fuxi_hwdt_bark;$|static unsigned fuxi_hwdt_bark = 1;   // claude 11-27: on by default (args are full); fuxi-hwdt-bark=0 turns it off|' $F
grep -n 'fuxi_hwdt_bark = 1' $F
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: hwdt bark on by default when fuxi-hwdt is armed (fuxi-hwdt-bark=0 off): args are full"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
