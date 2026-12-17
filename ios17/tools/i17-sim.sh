#!/bin/bash
# dry run of the baseband scripts of the CI workflow, in order
set -e; S=/root/fuxi/ios17/sim; F=/root/fuxi/ci17/.github/fuxi; rm -rf $S; mkdir -p $S; cd $S
git -C /root/fuxi/friends/Kerfand_UniXNU-Fuxi-Arm64e-iOS17.git archive f0ae963 | tar x
export KERFAND_GIT=/root/fuxi/friends/Kerfand_UniXNU-Fuxi-Arm64e-iOS17.git
python3 $F/port-ceb-baseband.py device
[ "$1" = base ] || python3 $F/port-i27-ipa.py device
for s in qrtr-stall fuxi-uim-1slot fuxi-modem-irqfix fuxi-ppm-bb-only fuxi-bb-post-online fuxi-modem-quiet fuxi-bb-data-and-ind bbreg-kick fuxi-hwdt-early; do echo "-- $s"; python3 $F/$s.py device 2>&1 | tail -3; done
echo SIM OK
