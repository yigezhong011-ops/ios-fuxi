set -euo pipefail
# Claude 2026-11-27: dry-run port-ceb-baseband.py on a f0ae963 device/ tree, then the CI patchers that touch the same files after it.
T=/root/bbtest; rm -rf $T; mkdir -p $T; cd $T
git -C /root/fuxi/up/kerfand archive f0ae963 device | tar -x
cp /root/fuxi/up/kerfand/../../ci-new/.github/fuxi/k-ceb99ca/FuxiBluetooth.cpp device/package/ 2>/dev/null || cp /root/fuxi/ci-new/.github/fuxi/k-ceb99ca/FuxiBluetooth.cpp device/package/
KERFAND_GIT=/root/fuxi/up/kerfand python3 /mnt/e/DSH-Fuxi/dump/wsl/port-ceb-baseband.py device
echo "== second run (idempotent?)"
KERFAND_GIT=/root/fuxi/up/kerfand python3 /mnt/e/DSH-Fuxi/dump/wsl/port-ceb-baseband.py device 2>&1 | tail -3
P=/root/fuxi/ci-new/.github/fuxi
B=device/ios17/overlay/scripts/build-ios17-legacy-display.py
python3 -c "import ast,sys; ast.parse(open('$B').read()); print('build script parses')"
echo "== later CI patchers"
python3 $P/patch-v4-splash-panelhz.py fwslot $(find device -name FuxiAdspFirmware.cpp) 2>&1 | tail -1
python3 $P/patch-v4-splash-panelhz.py modem $(find device -name ModemProbe.cpp) 2>&1 | tail -1
python3 $P/patch-v4-splash-panelhz.py adsp $(find device -name AdspProbe.cpp) 2>&1 | tail -1
python3 $P/patch-v4-splash-panelhz.py noibdump $B 2>&1 | tail -1
python3 $P/patch-swapstat-ts.py $B 2>&1 | tail -1
python3 -c "import ast; ast.parse(open('$B').read()); print('build script still parses')"
echo "== diff vs ceb99ca build script (modem part)"
git -C /root/fuxi/up/kerfand show ceb99ca:scripts/build-ios17-legacy-display.py > /tmp/bceb.py
diff <(grep -n -E 'MODEM|modem|coachz|srec|policy_record if' /tmp/bceb.py | sed 's/^[0-9]*://') <(grep -n -E 'MODEM|modem|coachz|srec|policy_record if' $B | sed 's/^[0-9]*://') || true
echo "== ld path check"; grep -n "which('ld')" $B
