#!/bin/bash
cd ~/ci/work/UniXNU-fuxi || exit 1
grep -rIl -i -E 'usbShot|SCREENSHOT|screen ?shot|fuxi-shot|SHOT ' --include=*.cpp --include=*.c --include=*.h --include=*.mm --include=*.md --include=*.py --include=*.ps1 . 2>/dev/null | grep -v '^./.git' | head -20
echo ---
grep -rIn -i -E 'usbShotCapture|"SHOT|SCREENSHOT' --include=*.cpp --include=*.c --include=*.py --include=*.md . 2>/dev/null | grep -v '^./.git' | head -15 | cut -c1-200
