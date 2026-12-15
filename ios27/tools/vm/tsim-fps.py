import re,sys
for p in sys.argv[1:]:
    t=open(p,'rb').read().decode('latin1'); r=[]
    for m in re.finditer(r'\[fuxi-tsim\] app (\d+) slot (\d+) gap-before (\d+) ms: first flip (\d+) ms, settled (\d+) ms, (\d+) flip steps \((\d+) frames\).*?longest pause (\d+) ms at (\d+) ms',t):
        r.append(tuple(map(int,m.groups())))
    r=[x for x in r if x[4]>x[3] and x[6]>3]
    n=len(r); 
    f=lambda x,k=0:1000*x[6]/(x[4]-x[3]-k)
    allf=sum(map(f,r))/n; nop=sum(1000*(x[6]-1)/max(1,(x[4]-x[3]-x[7])) for x in r)/n
    print(p[-32:],'n',n,'fps %.1f'%allf,'去掉最长停顿 %.1f'%nop,'停顿均 %.0f'%(sum(x[7] for x in r)/n),'停顿位置(相对首帧)均 %.0f'%(sum(x[8]-x[3] for x in r)/n))
    by={}
    for x in r: by.setdefault(x[1],[]).append(x)
    for s in sorted(by): v=by[s]; print('   slot',s,'n',len(v),'fps %.0f'%(sum(map(f,v))/len(v)),'pause',sorted(x[7] for x in v),'at',[x[8]-x[3] for x in v])
