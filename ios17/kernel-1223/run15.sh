#!/bin/bash
cd ~/i17; K=ws/UniXNU/out-ios17/fuxi/kernel/kernel.macho
./kbuild.sh > log/kb-amp15.log 2>&1; grep -E "error:|Error:|EXIT|undefined|build-ios17-hid|require|SystemExit|exceed|overlap" log/kb-amp15.log | tail -14 | cut -c1-260
grep -q "KBUILD_EXIT 0" log/kb-amp15.log && cp $K keep/kernel-d0cap2016-amp15.macho && echo "amp15 $(shasum -a 256 $K | cut -c1-8)"
echo 全部结束
