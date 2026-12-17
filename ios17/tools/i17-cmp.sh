#!/bin/bash
# 用法: bash dump/wsl/i17-cmp.sh b7apps b8apps   （L = 真正上屏间隔，以 L 为准）
cd /e/DSH-Fuxi || exit 1
for n in "$@"; do f=$(ls -t logs/com3-$n-[12]*.log 2>/dev/null | head -1); echo "== $n $f"; [ -n "$f" ] || continue
grep -aoE "fuxi seq [VFL][0-2] \S+" "$f" | awk -f dump/wsl/i17-seqstat.awk; done
