"""i17-active.py LOG... : frame rate while the screen moves, from the 5-10 s "fuxi frames" buckets with >= 300 frames.
Estimate: a frame in <=9 counts 8.33 ms, <=17 16.7, <=34 25, <=50 42. Gaps over 50 ms are pauses between gestures OR real stalls (cannot be told
apart here), so they are left out of the rate and listed per 1000 frames."""
import re,sys
R=re.compile(rb'fuxi frames: (\d+) frames, gaps <=9:(\d+) <=17:(\d+) <=34:(\d+) <=50:(\d+) <=100:(\d+) >100:(\d+)')
for f in sys.argv[1:]:
    rows=[tuple(map(int,m)) for m in R.findall(open(f,'rb').read())]; rows=[r for r in rows if r[0]>=300]
    if not rows: print(f[-40:],'no busy report'); continue
    fps=sorted(1000*sum(r[1:5])/(r[1]*8.33+r[2]*16.7+r[3]*25+r[4]*42) for r in rows); n=sum(r[0] for r in rows)
    print('%-42s reports %2d  moving fps min %.0f median %.0f max %.0f | on time %.1f%%  one late %.1f%%  17-50 ms %.1f%%  >50 ms %.0f per 1000'%(f.split('/')[-1],len(rows),fps[0],fps[len(fps)//2],fps[-1],100*sum(r[1] for r in rows)/n,100*sum(r[2] for r in rows)/n,100*sum(r[3]+r[4] for r in rows)/n,1000*sum(r[5]+r[6] for r in rows)/n))
