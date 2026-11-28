set -euo pipefail
# Claude 11-28: bb9b = 6fec0b0 + proc_pid declaration in zzz-webkit-msgfilter.patch (RELEASE reference build: undeclared proc_pid)
cd /root/fuxi/ci-new
BASE=${BASE:-6fec0b0}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }
P=.github/fuxi/zzz-webkit-msgfilter.patch
python3 - "$P" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
old = '+\t\tstatic uint32_t fuxi_filtered;\n'
assert s.count(old) == 1
s = s.replace(old, '+\t\tstatic uint32_t fuxi_filtered; extern int proc_pid(struct proc *p);   /* fuxi: RELEASE config has no declaration */\n', 1)
open(p, 'w').write(s)
EOF
grep -n 'extern int proc_pid' $P | cut -c1-120
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb9b: declare proc_pid in zzz-webkit-msgfilter.patch (RELEASE reference build)"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
