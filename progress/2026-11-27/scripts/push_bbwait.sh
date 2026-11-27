set -euo pipefail
# Claude 2026-11-27: port-ceb-baseband.py step 5 - waitEvents thread_block fix (bb15: kernel_task 105%).
cd /root/fuxi/ci-new
BASE=${BASE:-aca6057}
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
cp /mnt/e/DSH-Fuxi/dump/wsl/port-ceb-baseband.py .github/fuxi/port-ceb-baseband.py
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: baseband - FuxiModemProbe waitEvents never blocked (assert_wait_timeout returns THREAD_WAITING, no thread_block): serviceLink spun a core"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
