"""dsc-ref.py SUBCACHE string...: vmaddr of NUL-delimited strings, code refs (adrp+add / adr) in all subcache text within 64 MiB, CFString refs"""
import struct,sys,glob,os
D='/root/fuxi/ios17/dsc/'; f=D+sys.argv[1]
def maps(p):
    h=open(p,'rb').read(0x200); o,n=struct.unpack_from('<II',h,0x10); b=open(p,'rb').read(o+32*n)
    return [struct.unpack_from('<QQQII',b,o+32*i) for i in range(n)]
d=open(f,'rb').read(); M=maps(f); print([(hex(a),hex(s),hex(o),p) for a,s,o,_,p in M])
def va(o): return next(a+o-fo for a,s,fo,_,_ in M if fo<=o<fo+s)
want={}
for s in sys.argv[2:]:
    k=0; b=b'\0'+s.encode()+b'\0'
    while (k:=d.find(b,k))>=0: want[va(k+1)]=s; k+=1
print({hex(k):v for k,v in want.items()})
import array
for a,s,fo,_,p in M:
    if not p&4: continue
    W=array.array('I'); W.frombytes(d[fo:fo+s//4*4])
    for i,w in enumerate(W):
        if (w&0x1f000000)!=0x10000000: continue
        imm=((w>>29)&3)|(((w>>5)&0x7ffff)<<2); imm-=(1<<21) if imm>>20 else 0; pc=a+4*i
        if w>>31:
            pg=(pc&~0xfff)+(imm<<12); r=w&31
            for j in range(i+1,min(i+5,len(W))):
                x=W[j]
                if (x&0xffc00000)==0x91000000 and ((x>>5)&31)==r:
                    if pg+((x>>10)&0xfff) in want: print(hex(a+4*j),want[pg+((x>>10)&0xfff)])
                    break
        elif pc+imm in want: print(hex(pc),want[pc+imm])
