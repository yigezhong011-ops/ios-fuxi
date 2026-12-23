#!/usr/bin/env python3
# 屏幕真实帧数（按屏幕换画面算，不按交出时间）：整 10 秒窗口里换了多少次画面 ÷10；另给锁存间隔分布（L 列，8.33 ms 的倍数）。用法: shown-fps.py 日志...
import re, sys
D = '0123456789abcdefghijklmnopqrstuvwxyz'
for f in sys.argv[1:]:
    ph = []; cur = None; seq = {}
    for l in open(f, 'rb'):
        m = re.search(rb'fuxi seq L(\d) ([0-9a-z.+]+)', l)
        if m: seq[int(m[1])] = m[2].decode()
        m = re.search(rb'fuxi frames: (\d+) frames', l)
        if m:
            n = int(m[1]); L = ''.join(seq.values()); seq = {}
            if n >= 400:
                if cur is None: cur = []; ph.append(cur)
                cur.append((n, [D.index(c) for c in L if c not in '.+']))
            else: cur = None
    print('==', f.split('/')[-1][5:-4])
    for i, p in enumerate(ph):
        w = [n for n, _ in p]; x = [v for _, a in p for v in a]; k = max(len(x), 1); mid = [v for v in x if v <= 50]
        print(f'   第{i+1}段 每秒换画面 {" ".join(f"{n/10:.0f}" for n in w)}（最好的 10 秒 {max(w)/10:.0f}） | 换画面间隔: 每次刷新都换 {100*sum(v<=11 for v in x)/k:.1f}% 隔 1 次 {100*sum(11<v<=20 for v in x)/k:.1f}% 隔更多 {100*sum(v>20 for v in x)/k:.1f}% | 动的时候 {1000*len(mid)/max(sum(mid),1):.0f} 帧/秒（有记录 {len(x)} 帧）')
