#!/bin/bash
for f in $(find ~/ci/work -name 'libFuxiAppleID.dylib' -newer ~/ci/logs/build-17.log 2>/dev/null | head -5); do
  echo "== ${f/#$HOME/~} $(stat -f '%Sm %z' "$f")"
  strings -a "$f" | grep -E 'FuxiFakeBoot|fuxi-fakeboot|shouldBoot' | head -5
done
grep -n -i -E 'FuxiAppleID|appleid' ~/ci/logs/build-18.log | head -15 | cut -c1-200
