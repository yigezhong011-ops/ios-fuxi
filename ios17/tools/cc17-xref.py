import struct,sys,re
d=open(sys.argv[1],'rb').read(); pats=[p.encode() for p in sys.argv[2:]]
at=32; secs=[]
for _ in range(struct.unpack_from('<I',d,16)[0]):
    c,n=struct.unpack_from('<II',d,at)
    if c==0x19:
        k=at+72
        for _ in range(struct.unpack_from('<I',d,at+64)[0]):
            a,sz,o=struct.unpack_from('<QQI',d,k+32); secs.append((d[k:k+16].rstrip(b'\0').decode(),a,sz,o)); k+=80
    at+=n
T=next(s for s in secs if s[0]=='__text'); W=struct.unpack_from('<%dI'%(T[2]//4),d,T[3])
want={}
for s,a,sz,o in secs:
    if 'string' in s or s in('__oslogstring','__const'):
        b=d[o:o+sz]
        for p in pats:
            for m in re.finditer(re.escape(p),b):
                st=b.rfind(b'\0',0,m.start())+1; en=b.find(b'\0',m.start()); want[a+st]=b[st:en].decode('latin1')[:150]
refs={}
for i,w in enumerate(W):
    if (w&0x9f000000)==0x90000000:
        imm=((w>>29)&3)|(((w>>5)&0x7ffff)<<2); imm-= (1<<21) if imm>>20 else 0
        pc=T[1]+4*i; pg=(pc&~0xfff)+(imm<<12); r=w&31
        for j in range(i+1,min(i+6,len(W))):
            x=W[j]
            if (x&0xffc00000)==0x91000000 and ((x>>5)&31)==r:
                t=pg+((x>>10)&0xfff)
                if t in want: refs.setdefault(t,[]).append(T[1]+4*j)
                break
    elif (w&0x9f000000)==0x10000000:
        imm=((w>>29)&3)|(((w>>5)&0x7ffff)<<2); imm-= (1<<21) if imm>>20 else 0
        t=T[1]+4*i+imm
        if t in want: refs.setdefault(t,[]).append(T[1]+4*i)
def fn(a):
    i=(a-T[1])//4
    while i>0 and W[i]!=0xd503237f: i-=1
    return T[1]+4*i
for t,s in sorted(want.items()): print(hex(t),repr(s),[(hex(x),'fn '+hex(fn(x))) for x in refs.get(t,[])][:6])
