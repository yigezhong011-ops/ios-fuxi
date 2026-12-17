#!/bin/bash
# i17-fetch-pack.sh RUN_ID LABEL : CI kernel of yigezhong011-ops/unixnu-ci -> bb17/LABEL-auto10.img (J1-auto10 + that kernel + data gate fixup)
# and bb17/LABEL-nm-auto10.img (the same on nm17a-auto10, i.e. with the native driver)
set -euo pipefail
R=$1; N=$2; E=/mnt/e/DSH-Fuxi; A=https://api.github.com/repos/yigezhong011-ops/unixnu-ci/actions; D=/root/fuxi/ios17/ci-$R; mkdir -p $D; cd $D
T=$(tr -d '\r\n ' < $E/token2.txt); g(){ curl -sf -H "Authorization: Bearer $T" -H "User-Agent: fuxi-client" "$@"; }
id=$(g $A/runs/$R/artifacts | python3 -I -c "import json,sys;print(next(a['id'] for a in json.load(sys.stdin)['artifacts'] if a['name']=='unixnu-fuxi-ios17-kernel'))")
u=$(curl -s -o /dev/null -w '%{redirect_url}' -H "Authorization: Bearer $T" -H "User-Agent: fuxi-client" $A/artifacts/$id/zip); curl -sfL -o art.zip "$u"; unzip -oq art.zip -d x; ls -la x
mkdir -p k; age -d -i $E/keys/age-ci.key x/ios17-kernel.tgz.age | tar xz -C k; ls -la k; K=k/kernel.macho
for s in "ipa17" "ipa-data modem rx ep" "MFSE message" "qcom-usb-ctl" "fuxi hwdt: stall watch" "bite after" "text-fixup: %s" "SNAPSHOT_PLACEHOLDER"; do [ "$s" = SNAPSHOT_PLACEHOLDER ] || echo "$(grep -acF "$s" $K) x '$s'"; done
python3 -I - $K /root/fuxi/ios17/j1/kernel.macho <<'P'
import struct,sys
def segs(p):
    b=open(p,'rb').read(); n=struct.unpack_from('<I',b,16)[0]; at=32; r={}
    for _ in range(n):
        c,s=struct.unpack_from('<II',b,at)
        if c==0x19: r[b[at+8:at+24].rstrip(b'\0').decode()]=struct.unpack_from('<QQQQ',b,at+24)
        at+=s
    return len(b),r
a,b=segs(sys.argv[1]),segs(sys.argv[2]); print('kernel bytes',a[0],'J1',b[0]); print('segments only in one:',set(a[1])^set(b[1]))
for s in a[1]:
    if s in b[1] and abs(a[1][s][1]-b[1][s][1])>0x100000: print('size differs',s,hex(a[1][s][1]),hex(b[1][s][1]))
P
F="CommCenter,1043930,40020037,12000014 --fix CommCenter,1124094,40020037,12000014 --fix CommCenter,1195230,60000036,1f2003d5 --fix CommCenter,1196564,60000036,1f2003d5 --fix CommCenter,fe92b0,e8030034,1f2003d5 --fix CommCenter,e464e0,00070054,1f2003d5 --fix dyld_shared_cache_arm64e.39,2aac66c,198c0695,00008052"
python3 $E/dump/wsl/i17-pack.py $E/J1-auto10.img $E/bb17/$N-auto10.img --kernel $K --fix $F | grep -E 'kernel|fixups|changed|WROTE'
python3 $E/dump/wsl/i17-pack.py $E/nm17/nm17a-auto10.img $E/bb17/$N-nm-auto10.img --kernel $K --fix $F | grep -E 'changed|WROTE'
