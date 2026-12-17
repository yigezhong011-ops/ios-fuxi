#!/bin/bash
# pack-drv.sh BASELABEL BUNDLE_DIR OUTLABEL : 一律从干净的 BASELABEL-nm-auto10.img 起，换驱动 + 8 GiB
set -euo pipefail; E=/mnt/e/DSH-Fuxi; B=$1; O=$E/bb17/$3-8g-auto10.img; [ -e $O ] && { echo "REFUSED: $O 已存在"; exit 1; }; cd /tmp
python3 $E/dump/wsl/nm17-swap.py $E/bb17/$B-nm-auto10.img $E/$2 $E/bb17/$3-tmp.img | grep -E "WROTE|cdhash|rror|REFUSED"
python3 $E/dump/wsl/adt-memsize-inplace.py $E/bb17/$3-tmp.img $O 0x200000000 | tail -1
rm -f $E/bb17/$3-tmp.img; S=$(stat -c %s $O); [ $S -lt 100663296 ] || { echo "REFUSED: $S 超过上限"; exit 1; }; echo "OK $O $S $(sha256sum $O | cut -c1-8)"
