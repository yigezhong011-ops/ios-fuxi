"""i17-goal.py LOG...: frame goal check. 2 s swapstat windows with 100+ frames (screen moving the whole time), early = while lsd/daemons still run (total CPU > 120 %)."""
import re,sys,statistics as S
for f in sys.argv[1:]:
    rows=[];cpu=999;prev=None
    for l in open(f,errors='replace'):
        m=re.search(r'cpu top:.* all (\d+)%',l)
        if m: cpu=int(m[1])
        m=re.match(r'\s*(\d+) gpu swapstat ok (\d+) .*?fence (\d+) .*?total (\d+)',l)
        if m:
            t,ok,fe,tot=map(int,m.groups())
            if prev and t>prev[0]:
                dt=(t-prev[0])/19.2e6 if t-prev[0]<1e9 else 0
                n=ok-prev[1]
                if 1.5<dt<2.6 and n>=100: rows.append((n/dt,(fe-prev[2])/n,(tot-prev[3])/n/1000,cpu))
            if not prev or t>prev[0]: prev=(t,ok,fe,tot)
    for name,r in(('all',rows),('early (cpu>150%)',[x for x in rows if x[3]>150]),('settled',[x for x in rows if x[3]<=150])):
        if r:
            v=sorted(x[0] for x in r); print(f"{f[-28:]} {name:17} n={len(v):2} min {v[0]:.0f} median {S.median(v):.0f} max {v[-1]:.0f}  >=100: {sum(x>=100 for x in v)}/{len(v)}  fence waits {100*S.mean(x[1] for x in r):.0f}%  swap wait {S.mean(x[2] for x in r):.1f} ms")
