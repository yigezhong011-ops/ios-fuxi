#!/bin/bash
# read-only (Claude 2026-12-10): who sets PE_halt_restart on fuxi, and the panic tail around debug.c 1540-1720.
cd ~/ci/work/UniXNU-fuxi || exit 1
grep -n -B2 -A8 'PE_halt_restart' package/BootUsbDebugGlue.c | cut -c1-200 | head -50
X=~/ci/work/UniXNU/out/fuxi/ios-27.0.1-24A446-v57ap/fuxi/tree/.cache/xnu-work
echo ---- debug.c 1540-1570 / 1655-1716
sed -n '1540,1570p;1655,1716p' $X/osfmk/kern/debug.c | cut -c1-160
echo ---- PEHaltRestart
grep -n -A25 '^PEHaltRestart' $X/iokit/Kernel/IOPlatformExpert.cpp | cut -c1-160 | head -50
