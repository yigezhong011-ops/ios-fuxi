#!/bin/bash
# read-only (Claude 2026-12-10): where FuxiHwdt.inc.c is included and called, and its arm path (SDAM map + write + Gunyah arm).
cd ~/ci/work/UniXNU-fuxi || exit 1
git grep -n -E 'FuxiHwdt\.inc\.c|fuxi_hwdt_(arm|start|init|boot)|fuxi-hwdt-boot' -- . | grep -v '^docs/' | cut -c1-200 | head -20
echo ---- FuxiHwdt.inc.c functions
grep -n -E '^(static |extern |void|int|bool|uint)[^;]*\(' package/FuxiHwdt.inc.c | cut -c1-160
echo ---- arm body
sed -n '160,240p' package/FuxiHwdt.inc.c | cut -c1-170
echo ---- BootResetCore entry points
grep -n -E '^(static )?(inline )?[a-z_ ]+\s+br_[a-z0-9_]+\(' package/BootResetCore.h | cut -c1-160
grep -n -i -E 'smc|hvc|0x84000009' package/BootResetCore.h | cut -c1-160 | head
