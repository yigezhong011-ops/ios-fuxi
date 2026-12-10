#!/bin/bash
# read-only grep (Claude 2026-12-10): what happens after a panic on fuxi — does anything reset the SoC?
cd ~/ci/work/UniXNU-fuxi || exit 1
git log -1 --format='%h %s' | cut -c1-100
git grep -n -i -E 'psci.*(reset|system_reset)|0x84000009|0x8400000[89]|PEHaltRestart|halt_restart|panic.*(reboot|reset|fastboot)|reboot.?reason|SDAM' -- '*.c' '*.cpp' '*.h' '*.patch' '*.py' | grep -v -E '^docs/' | cut -c1-220 | head -60
echo ---- UniXNU
cd ~/ci/work/UniXNU && git grep -n -i -E 'psci.*(reset|system_reset)|0x84000009|PEHaltRestart|halt_restart' -- '*.c' '*.cpp' '*.h' '*.patch' | cut -c1-200 | head -30
