#!/bin/bash
# check-merge.sh 日志：合并镜像一轮之后，逐项看健康和每个新功能有没有真的数据。只读日志。
f=$1; c() { grep -acE "$1" "$f"; }; l() { grep -aE "$1" "$f" | tail -${2:-1} | cut -c1-210; }
echo "== 健康: panic $(c 'panic\(') ufs $(grep -aciE 'ufs.*(error|fail|timeout)' "$f") bridge退出 $(c 'bridge exited')"
echo "== SpringBoard 进程号（多于一个 = 重启过）: $(grep -aoE 'SpringBoard\[[0-9]+\]' "$f" | sort -u | tr '\n' ' ') backboardd: $(grep -aoE 'backboardd\[[0-9]+\]' "$f" | sort -u | tr '\n' ' ')"
echo "== 声音"; l 'fuxi audio: stage'
echo "== 震动 / 手电筒"; grep -aE '\[fuxi-(haptics|torch)\]' "$f" | grep -v reprint | sort -u | head -9 | cut -c1-210
echo "== 传感器启动"; grep -aE '\[sensors\] (start|fastrpc|SNS|rpc|smmu|arena|qrtr|hid|published|failed|alloc|setup|thread)' "$f" | awk '!s[$0]++' | head -24 | cut -c1-210
echo "== 传感器数据"; grep -aE '\[sensors\] (first|orientation|iOS asks|hid device|bad)' "$f" | awk '!s[$0]++' | head -24 | cut -c1-160
echo "== 自动亮度 / 指南针"; grep -aE 'fuxi-sensord\]|fuxi-spu' "$f" | awk '!s[$0]++' | head -24 | cut -c1-170
