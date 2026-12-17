#!/usr/bin/env python3
"""nm17-proto.py CLASSDUMP_DIR DRIVER.mm : iOS 17.7 protocol methods (required/optional) that the native driver classes do not implement."""
import re,sys,glob
d,src=sys.argv[1:3]
txt=''.join(open(f,errors='replace').read() for f in sorted(glob.glob(d+'/*.txt')))
def sel(line):
    m=re.match(r'^[-+]\s*\([^;]*?\)\s*(.*?);?\s*$',line)
    # strip return type with nested parens
    s=line[1:].strip()
    if s.startswith('('):
        n=0
        for i,c in enumerate(s):
            n+=(c=='(')-(c==')')
            if n==0: break
        s=s[i+1:]
    out='';n=0;s=s.split('{')[0].split(';')[0]
    t=''
    for c in s:
        if c=='(': n+=1; continue
        if c==')': n-=1; continue
        if n==0: t+=c
    if ':' not in t: return t.split()[0] if t.split() else ''
    return ''.join(re.findall(r'([A-Za-z_0-9]*):',t))and ''.join(x+':' for x in re.findall(r'([A-Za-z_0-9]*)\s*:',t))
protos={};cls={}
cur=None;kind=None;opt=False
for l in txt.splitlines():
    m=re.match(r'^@protocol (\w+)\s*(?:<(.*?)>)?',l)
    if m and not l.rstrip().endswith(';'):
        cur=protos.setdefault(m[1],{'inh':set(),'req':set(),'opt':set()}); cur['inh']|=set(x.strip() for x in (m[2] or '').split(',') if x.strip()); opt=False; kind='p'; continue
    m=re.match(r'^@interface (\w+)\s*:?\s*(\w*)',l)
    if m: cur=cls.setdefault(m[1],{'super':m[2],'m':set()}); kind='c'; continue
    if l.startswith('@end'): cur=None
    if cur is None: continue
    if l.startswith('@optional'): opt=True
    if l.startswith('@required'): opt=False
    if l[:1] in '-+':
        s=sel(l)
        if kind=='p': cur['opt' if opt else 'req'].add(s)
        else: cur['m'].add(s)
    if kind=='p' and l.startswith('@property'):
        pass
drv={};cur=None
s=open(src,errors='replace').read()
# join multi-line method heads
lines=s.splitlines();i=0
decl={}
for l in lines:
    m=re.match(r'^@interface (\w+)\s*:\s*(\w+)\s*(?:<(.*)>?)?',l)
    if m: decl[m[1]]=(m[2],m[3] or '')
while i<len(lines):
    l=lines[i]
    m=re.match(r'^@implementation (\w+)',l)
    if m: cur=drv.setdefault(m[1],set())
    elif l.startswith('@end'): cur=None
    elif cur is not None and re.match(r'^[-+]\s*\(',l):
        h=l
        while '{' not in h and i+1<len(lines): i+=1; h+=' '+lines[i].strip()
        cur.add(sel(h))
    elif cur is not None and l.startswith('@synthesize'):
        for x in re.findall(r'(\w+)\s*(?:=|,|;)',l[11:]): cur.add(x); cur.add('set'+x[:1].upper()+x[1:]+':')
    i+=1
for m in re.finditer(r'class_addMethod[^;]*?@selector\(([^)]*)\)',s): drv.setdefault('*dyn',set()).add(m[1])
def allreq(p,k,seen=None):
    seen=seen if seen is not None else set()
    if p in seen or p not in protos: return set()
    seen.add(p); r=set(protos[p][k])
    for q in protos[p]['inh']: r|=allreq(q,k,seen)
    return r
def supers(c):
    r=set()
    while c in cls: r|=cls[c]['m']; c=cls[c]['super']
    return r
print(len(protos),'protocols',len(cls),'classes; driver classes',len(drv))
pairs=sys.argv[3:]
for c in drv:
    sup,pr=decl.get(c,('?',''))
    ps=[x for x in re.findall(r'\w+',pr) if x in protos]
    have=drv[c]|supers(sup)|set().union(*[drv.get(x,set()) for x in [sup]])
    miss=set().union(*[allreq(p,'req') for p in ps]) - have if ps else set()
    nsobj=set('class self superclass hash description debugDescription isEqual: isKindOfClass: isMemberOfClass: conformsToProtocol: respondsToSelector: performSelector: performSelector:withObject: performSelector:withObject:withObject: isProxy retain release autorelease retainCount zone'.split())
    miss-=nsobj
    print(f'\n### {c} : {sup} (super on iOS17: {sup in cls or sup=="NSObject"}) <{",".join(ps)}> has {len(drv[c])}, missing {len(miss)}')
    for x in sorted(miss): print('   ',x)
