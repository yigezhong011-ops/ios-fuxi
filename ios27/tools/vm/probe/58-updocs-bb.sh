#!/bin/bash
# Claude 2026-12-10 night: grep upstream docs/comments for the iOS 27 baseband boot path (text only).
cd ~/ci/work/UniXNU-fuxi
git fetch -q origin 2>/dev/null; git log -1 --format='%h %ci' origin/main 2>/dev/null
git grep -n -i -E 'boot\.mod|BootModule|changeState|Listening for PCI|probeVariant|transport is ready|ResetDetection|Faking bootup|MAVBasebandAssets|registration|registered|CREG|attach' origin/main -- docs platform package '*.md' 2>/dev/null | cut -c1-230 | head -40
echo "##### baseband docs list"
git ls-tree -r --name-only origin/main | grep -iE 'baseband|coachz|modem|cell' | head -30
