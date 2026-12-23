#!/bin/bash
# pack-merge-all.sh base：第一步，做带新程序的底子（原内核）和各参数版；pack-merge-all.sh kernel 新内核 前缀：第二步，换内核
D=/mnt/e/DSH-Fuxi; T=/root/fuxi/merge3; mkdir -p $T; cd $T
if [ "$1" = base ]; then rm -f $T/*.img
 A=$D/bb17/appleid; python3 -I $D/dump/wsl/pack-addon-files.py $D/mall10h_d0cap_amp2e_v4tb_tmp.img $T/us.img lib/fuxi-gnss-bridge=$A/fuxi-sensord17@755 btd/fuxi-gnss-bridge=$A/fuxi-gnss-bridge@755 sensors/pack.bin=$A/pack.bin@644 | grep -E "换|加|信任|WROTE"
 python3 -I $D/dump/wsl/set-bootarg.py us.img h.img haptics=6 | grep 参数长度
 for n in 207 719 15; do ( python3 -I $D/dump/wsl/set-bootarg.py h.img s$n.img fuxisensors=$n | grep 参数长度 | sed "s/^/s$n /" ) & done; wait
else for p in 207:full 719:fullchk 15:s15; do ( n=${p%%:*}; t=${p##*:}; o=$D/mall10h_d0cap_$3_${t}_tmp.img; rm -f out-$t.img
 python3 -I $D/dump/wsl/set-kernel.py s$n.img out-$t.img $D/bb17/mall10h-tsim120-d0cap2016-amp2-kernel.macho $D/$2 > $t.log 2>&1 && cp out-$t.img $o; grep -E "变化|已写|Error" $t.log | sed "s/^/$t /" ) & done; wait; fi
