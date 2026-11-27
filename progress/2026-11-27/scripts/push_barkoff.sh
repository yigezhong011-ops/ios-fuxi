set -euo pipefail
# Claude 2026-11-27 23:40: revert fd3e48e (bark on by default). btbark (fd3e48e kernel) hung in the verbose kernel text before COM3,
# like w-bark2 earlier: bark armed at boot stops the boot. Back to opt-in (fuxi-hwdt-bark=1).
cd /root/fuxi/ci-new
BASE=${BASE:-aad483b}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
F=.github/fuxi/FuxiHwdt.inc.c
[ "$(grep -c '^static unsigned fuxi_hwdt_bark = 1;' $F)" = "1" ]
sed -i 's|^static unsigned fuxi_hwdt_bark = 1;.*$|static unsigned fuxi_hwdt_bark;|' $F
grep -n '^static unsigned fuxi_hwdt_bark' $F
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: hwdt bark back to opt-in: bark on by default hung the boot in the kernel text (btbark, w-bark2)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
