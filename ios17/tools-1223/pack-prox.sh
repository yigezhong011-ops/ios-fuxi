#!/bin/bash
# pack-prox.sh base | kernel 新内核 前缀：靠近熄屏 + 自动亮度（fuxisensors 479 = 479+16 日常；991 = 再加自检）。不碰 merge3 和候选镜像。
D=/mnt/e/DSH-Fuxi; T=/root/fuxi/merge-prox; mkdir -p $T; cd $T; W=$D/dump/wsl; A=$D/bb17/appleid
if [ "$1" = base ]; then rm -f $T/us.img $T/h.img $T/s479.img $T/s991.img
 python3 -I $W/pack-addon-files.py $D/mall10h_d0cap_amp2e_v4tb_tmp.img us.img lib/fuxi-gnss-bridge=$A/fuxi-sensord17-prox@755 btd/fuxi-gnss-bridge=$A/fuxi-gnss-bridge@755 sensors/pack.bin=$A/pack.bin@644 && python3 -I $W/set-bootarg.py us.img h.img haptics=6 | grep 参数长度
 for n in 479 991; do ( python3 -I $W/set-bootarg.py h.img s$n.img fuxisensors=$n | grep 参数长度 | sed "s/^/s$n /" ) & done; wait
else for p in 479:prox 991:proxchk; do ( n=${p%%:*}; t=${p##*:}; o=$D/mall10h_d0cap_$3_${t}_tmp.img; rm -f out-$t.img
 python3 -I $W/set-kernel.py s$n.img out-$t.img $D/bb17/mall10h-tsim120-d0cap2016-amp2-kernel.macho $D/$2 > $t.log 2>&1 && cp out-$t.img $o; grep -E "变化|已写|Error" $t.log | sed "s/^/$t /" ) & done; wait; fi
