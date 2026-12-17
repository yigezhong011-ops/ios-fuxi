"""bb-unanswered.py LOG.. : host requests (type 0) never answered (type 2), in order, with the time; plus last answered before the first stuck run"""
import re,sys
R=re.compile(r'COACHZ qmi: (host|to-host) ch (\d+) svc (0x\w+) cid (\d+) type (\d+) msg (0x\w+) txn (\d+) len (\d+) err (0x\w+) n \d+ t (\d+)')
for f in sys.argv[1:]:
    q={}; un=[]; opens=[]; t=0; ev=[]
    for i,l in enumerate(open(f,'rb').read().decode('latin1').splitlines()):
        if 'sahara restart on channel open' in l: opens.append((i,t)); ev.append(('OPEN',i,t)); q={} if False else q
        m=R.search(l)
        if not m: continue
        d,ch,s,c,ty,msg,tx,ln,err,t=m.groups(); t=int(t)
        k=(s,c,msg,tx)
        if ty=='0': q[k]=(i,t,ln); ev.append(('req',i,t,k))
        elif ty=='2' and k in q: q.pop(k); 
    print('==',f.split('/')[-1],'opens',[o[1] for o in opens][:6]); 
    for k,(i,t,ln) in sorted(q.items(),key=lambda x:x[1][0])[:22]: print('  line %d t %d svc %s cid %s msg %s txn %s len %s'%((i,t)+k+(ln,)))
