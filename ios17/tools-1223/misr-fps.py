#!/usr/bin/env python3
# 画面真的变了几次（fuxi-misr=1）：每 10 秒窗口给 换上次数 / 真正变化次数 / 每秒变化，并列出变化间隔。用法: misr-fps.py 日志...
import re, sys
for f in sys.argv[1:]:
    b = open(f, 'rb').read(); print('==', f.split('/')[-1][5:-4], [m.decode() for m in re.findall(rb'fuxi misr: mixers [^\r\n]*', b)][:1])
    R = [tuple(map(int, m[:7])) + (m[7].decode(),) for m in re.findall(rb'fuxi misr: (\d+) latches (\d+) changed, gaps <=9:(\d+) <=17:(\d+) <=34:(\d+) <=50:(\d+) more:(\d+) ctrl (\w+)', b)]
    for k, r in enumerate(R):
        if r[0] >= 300: print(f'   窗口{k+1}: 换上 {r[0]/10:.0f}/秒 真变 {r[1]/10:.0f}/秒 同画面 {r[0]-r[1]} 次 | 变化间隔 <=9:{r[2]} <=17:{r[3]} <=34:{r[4]} <=50:{r[5]} 更长:{r[6]} ctrl {r[7]}')
    a = sum(r[0] for r in R if r[0] >= 300); c = sum(r[1] for r in R if r[0] >= 300)
    if a: print(f'   合计 换上 {a} 真变 {c} = {100*c/a:.1f}%')
