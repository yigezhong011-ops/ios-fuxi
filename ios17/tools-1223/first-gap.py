#!/usr/bin/env python3
"""first-gap.py 日志…：每段动作开头的停顿。V 行=两次换上画面的间隔(ms，36 进制)。静止(+ 或 >60 ms)后头 6 帧里 13–60 ms 的格子算“开头停顿”，其余算“途中”。"""
import re, sys
D = '0123456789abcdefghijklmnopqrstuvwxyz'
for f in sys.argv[1:]:
    seq = {}; first = []; mid = []; starts = frames = 0
    for l in open(f, 'rb'):
        m = re.search(rb'fuxi seq V(\d) ([0-9a-z.+]+)', l)
        if m: seq[int(m[1])] = m[2].decode()
        if re.search(rb'fuxi frames: \d+ frames', l) and seq:
            s = ''.join(seq[k] for k in sorted(seq)); seq = {}; since = 99
            for c in s:
                if c == '.': continue
                if c == '+': since = 0; starts += 1; continue
                v = D.index(c); frames += 1; since += 1
                if v >= 13: (first if since <= 6 else mid).append(v)
    print(f"{f.split('/')[-1][5:-4]}: 起步 {starts} 次, 开头停顿 {len(first)} 格 合计 {sum(first)} ms, 途中 >=13 ms {len(mid)}/{frames} 格 = {100*len(mid)/max(frames,1):.2f}% 平均 {sum(mid)/max(len(mid),1):.0f} ms, >=20 ms {sum(v>=20 for v in mid)}")
