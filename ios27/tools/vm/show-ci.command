#!/bin/bash
# 在 macOS 桌面上实时显示本地 CI（Claude 2026-12-10）。双击 ~/ci/show-ci.command 或从 ssh 用 open 打开。
# 每 3 秒刷新：正在跑的编译/探查进程，以及最新日志的最后 35 行。关窗口不影响编译。
while true; do
  clear
  echo "======== 本地 CI 实时状态  $(date '+%H:%M:%S') ========"
  if pgrep -f 03-build.sh >/dev/null; then echo "编译：正在进行"; else echo "编译：空闲"; fi
  P=$(pgrep -fl 'ci/probe/' | grep -v pgrep | awk '{print $NF}' | head -3)
  if [ -n "$P" ]; then echo "只读探查：正在跑 $P"; else echo "只读探查：无"; fi
  L=$(ls -t ~/ci/logs/*.log 2>/dev/null | head -1)
  echo "最新日志：$L（$(date -r "$L" '+%H:%M:%S') 更新）"
  echo "------------------------------------------------"
  [ -n "$L" ] && tail -n 35 "$L" | cut -c1-160
  sleep 3
done
