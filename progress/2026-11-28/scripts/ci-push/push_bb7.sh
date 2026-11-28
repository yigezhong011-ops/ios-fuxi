set -euo pipefail
# Claude+Gemini 11-28 (bb7):
#   1) fuxi-adt-disable-jobs.py: BootWatchdogPolicy.c also reads ADT /chosen/sheng-disable-jobs (0 boot-args bytes, up to 1023 B)
#   2) zzz-fuxi-bb-fw-mount.patch: XNU patch (after ios17-zaudio-hal-mount.patch) for 3-stage single-copy Mav16 firmware union-mount
#   3) FuxiHwdt.inc.c: TIMER_CALL_SYS_CRITICAL | TIMER_CALL_LOCAL pinned to CPU 0 (via thread_bind(cpu_to_processor(0)))
#   4) fuxi-ppm-bb-only.py: ApplePPM CPMSSupported 0xffffffff -> 0x80 (bit 7 baseband only; stops audiomxd speaker bit 8 crash)
cd /root/fuxi/ci-new
BASE=${BASE:-88c242e}
[ "$(git rev-parse --short=7 HEAD)" = "$BASE" ] || { echo "HEAD is not $BASE: $(git rev-parse --short=7 HEAD)"; exit 1; }
[ -z "$(git status --porcelain)" ] || { git status --porcelain; exit 1; }

tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/FuxiHwdt.inc.c > .github/fuxi/FuxiHwdt.inc.c
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/fuxi-adt-disable-jobs.py > .github/fuxi/fuxi-adt-disable-jobs.py
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/fuxi-ppm-bb-only.py > .github/fuxi/fuxi-ppm-bb-only.py
tr -d '\r' < /mnt/e/DSH-Fuxi/dump/gemini/zzz-fuxi-bb-fw-mount.patch > .github/fuxi/zzz-fuxi-bb-fw-mount.patch

grep -c TIMER_CALL_LOCAL .github/fuxi/FuxiHwdt.inc.c
python3 -c "import ast; ast.parse(open('.github/fuxi/fuxi-adt-disable-jobs.py').read()); ast.parse(open('.github/fuxi/fuxi-ppm-bb-only.py').read())"

# Make fuxi-adt-disable-jobs.py skip non-matching copies (like fuxi-gpu-coherence-retry.py) while requiring >=1 patched
python3 - .github/fuxi/fuxi-adt-disable-jobs.py <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
old = "        assert s.count(INC_ANCHOR) == 1, f'{p}: INC_ANCHOR count={s.count(INC_ANCHOR)}'\n"
assert s.count(old) == 1
s = s.replace(old,
    "        if s.count(PARSE_ANCHOR) != 1 or s.count(BUF_OLD) != 1:\n"
    "            print('adt-disable-jobs: skip', p)\n"
    "            continue\n" + old)
open(p, 'w').write(s)
EOF

W=.github/workflows/ios17-grandslam.yml
A1='          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-modem-irqfix.py" device device-ios17 UniXNU'
A2='          for x in zz-vmm-hide; do cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/k-2a1c720/$x.patch" UniXNU/patches/xnu-10063-arm64e/$x.patch; done'
A3='          # 3) Hardware watchdog (FuxiHwdt.inc.c -> fuxi-hwdt=20)'
[ "$(grep -cxF "$A1" $W)" = "1" ]
[ "$(grep -cxF "$A2" $W)" = "1" ]
[ "$(grep -cxF "$A3" $W)" = "1" ]

python3 - "$W" "$A1" "$A2" "$A3" <<'EOF'
import sys
p, a1, a2, a3 = sys.argv[1:5]
s = open(p).read()

# 1) Narrow ApplePPM CPMSSupported to bit 7 (baseband only) right after fuxi-modem-irqfix.py
s = s.replace(a1 + '\n', a1 + '\n'
    '          # Gemini 11-28: ApplePPM CPMSSupported 0xffffffff -> 0x80 (bit 7 baseband only; stops audiomxd bit 8 crash)\n'
    '          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-ppm-bb-only.py" device device-ios17 UniXNU\n', 1)

# 2) Drop zzz-fuxi-bb-fw-mount.patch into UniXNU/patches/xnu-10063-arm64e/ (applies after ios17-zaudio-hal-mount.patch)
s = s.replace(a2 + '\n', a2 + '\n'
    '          # Gemini 11-28: 3-stage single-copy Mav16 baseband firmware union-mount (Kerfand 2a1c720 zz-xpc-manifest-mount firmware parts)\n'
    '          cp "$GITHUB_WORKSPACE/ci-self/.github/fuxi/zzz-fuxi-bb-fw-mount.patch" UniXNU/patches/xnu-10063-arm64e/zzz-fuxi-bb-fw-mount.patch\n', 1)

# 3) Patch BootWatchdogPolicy.c to read ADT /chosen/sheng-disable-jobs right before FuxiHwdt injection
s = s.replace(a3 + '\n',
    '          # Gemini 11-28: read /chosen/sheng-disable-jobs from ADT (0 boot-args bytes, up to 1023 B)\n'
    '          python3 "$GITHUB_WORKSPACE/ci-self/.github/fuxi/fuxi-adt-disable-jobs.py" device device-ios17 UniXNU\n\n'
    + a3 + '\n', 1)

open(p, 'w').write(s)
EOF

grep -nE 'fuxi-ppm-bb-only|zzz-fuxi-bb-fw-mount|fuxi-adt-disable-jobs' $W | cut -c1-170
git add -A .github; ! git grep -q 'YnBsaXN0MDD'
git diff --cached --stat
git -c user.name=fuxi-ci -c user.email=fuxi-ci@users.noreply.github.com commit -q -m "bb7: Mav16 fw union-mount, ADT sheng-disable-jobs, ApplePPM baseband-only bit 7, hwdt TIMER_CALL_LOCAL cpu0"
echo "COMMIT=$(git rev-parse --short HEAD)"
if [ "${DRY:-0}" = "1" ]; then git reset -q --hard $BASE; echo DRY; exit 0; fi
TOKEN=$(tr -d '\r\n ' < /mnt/e/DSH-Fuxi/token2.txt)
H="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
git -c http.extraHeader="$H" push -q https://github.com/pyhs5g27vr-hue/unixnu-ci.git HEAD:main
echo pushed
