"""bb-first.py GOOD BAD : host/modem QMI messages from a modem open to the next (or 400 lines), as svc/msg/type, and the first differences"""
import re,sys,collections
def seg(f,which):
    L=open(f,'rb').read().decode('latin1').splitlines(); o=[i for i,l in enumerate(L) if 'sahara restart on channel open' in l]
    a=o[min(which,len(o)-1)]; b=o[which+1] if which+1<len(o) else len(L); return L[a:b]
R=re.compile(r'(host|modem)\S* svc (0x\w+) cid \d+ type (\d+) msg (0x\w+)')
S={}
for f,w in ((sys.argv[1],0),(sys.argv[2],1)):
    s=seg(f,w); m=[R.search(l) for l in s]; c=collections.Counter(x.groups() for x in m if x); S[f]=c; print(f.split('/')[-1],'lines',len(s),'qmi',sum(c.values()))
g,b=S[sys.argv[1]],S[sys.argv[2]]
print('only good:',[(' '.join(k),v) for k,v in g.most_common() if k not in b][:40]); print('only bad:',[(' '.join(k),v) for k,v in b.most_common() if k not in g][:40])
