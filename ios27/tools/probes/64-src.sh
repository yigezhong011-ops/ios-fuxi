#!/bin/bash
cd ~/ci/work/UniXNU-fuxi && git log --oneline -1
grep -c FuxiFakeBoot package/FuxiAppleID.mm
grep -rn "FuxiAppleID.mm" scripts/*.py | head -5 | cut -c1-200
find . -name 'FuxiAppleID*.mm' -not -path './.git/*' | head
