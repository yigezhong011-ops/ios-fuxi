import struct,sys,subprocess
f=sys.argv[1]; off=int(sys.argv[2],16); d=open(f,'rb').read(); o=0
if d[:4]==b'\xca\xfe\xba\xbe':
    o=struct.unpack_from('>I',d,16)[0]
n=struct.unpack_from('<I',d,o+16)[0]; p=o+32; sec=[]; sy=None; tb=0
for _ in range(n):
    c,s=struct.unpack_from('<II',d,p)
    if c==0x19:
        nm=d[p+8:p+24].rstrip(b'\0').decode(); va,vs,fo,fs,_,_,ns,_=struct.unpack_from('<QQQQiiII',d,p+24)
        if nm=='__TEXT': tb=va
        for i in range(ns):
            q=p+72+80*i; sec.append((nm,d[q:q+16].rstrip(b'\0').decode())+struct.unpack_from('<QQ',d,q+32)+struct.unpack_from('<I',d,q+48))
    if c==2: sy=struct.unpack_from('<IIII',d,p+8)
    if c==0xb: dy=struct.unpack_from('<18I',d,p+8)
    if c==0x1b: print('uuid',d[p+8:p+24].hex())
    p+=s
a=tb+off; S=[]
for i in range(sy[1]):
    x,t,se,de,v=struct.unpack_from('<IBBHQ',d,o+sy[0]+16*i)
    if se and not t&0xe0: S.append((v,d[o+sy[2]+x:d.index(b'\0',o+sy[2]+x)].decode('latin1')))
S.sort(); import bisect
def sym(a):
    k=bisect.bisect_right(S,(a,'\xff'))-1; return (S[k][1],hex(a-S[k][0])) if k>=0 else None
print('symbols',len(S),'at',hex(a),sym(a))
import capstone
t=next(x for x in sec if x[1]=='__text'); md=capstone.Cs(capstone.CS_ARCH_ARM64,0); md.skipdata=True
b=a-0xb8; fo=o+t[4]+(b-t[2])
for i in md.disasm(d[fo:fo+0x1a0],b):
    e=''
    if i.mnemonic in('bl','b') : e=str(sym(int(i.op_str[1:],16)))
    print('%x %s %s %s'%(i.address,i.mnemonic,i.op_str,e))
