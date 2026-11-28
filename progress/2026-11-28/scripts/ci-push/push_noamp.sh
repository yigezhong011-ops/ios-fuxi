set -euo pipefail
# Claude+Gemini 11-28: drop the three zz-amp-* patches (amp/bb5: no frames, amp3 with cluster-types: hard hang at 75 s).
# Keeps vmm-hide, ApplePPM coachz, coherence retry, timer_call hwdt.
cd /root/fuxi/ci-new
BASE=${BASE:-b1dbd8e}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
W=.github/workflows/ios17-grandslam.yml
A='          for x in zz-vmm-hide zz-amp-edge zz-amp-esteal zz-amp-pcluster; do'
[ "$(grep -c -F "$A" $W)" = "1" ]
sed -i "s/for x in zz-vmm-hide zz-amp-edge zz-amp-esteal zz-amp-pcluster; do/for x in zz-vmm-hide; do/" $W
sed -i 's/# Claude 11-28: Kerfand 2a1c720 verbatim: vmm-hide on with fuxi-modem, AMP scheduling patches/# Claude 11-28: Kerfand 2a1c720 verbatim: vmm-hide on with fuxi-modem (AMP patches dropped: no frames \/ hard hang here)/' $W
grep -n 'k-2a1c720' $W | cut -c1-200
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "fuxi: drop the zz-amp-* patches (no frames without cluster-types, hard hang at 75 s with them)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
