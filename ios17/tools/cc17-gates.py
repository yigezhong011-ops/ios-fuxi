import struct,sys,capstone
d=open(sys.argv[1],'rb').read(); at=32; segs=[]
for _ in range(struct.unpack_from('<I',d,16)[0]):
    c,n=struct.unpack_from('<II',d,at)
    if c==0x19:
        nm=d[at+8:at+24].rstrip(b'\0').decode(); va,vs,fo,fs=struct.unpack_from('<4Q',d,at+24); segs.append((nm,va,fo,fs))
        k=at+72
        for _ in range(struct.unpack_from('<I',d,at+64)[0]):
            s=d[k:k+16].rstrip(b'\0').decode(); a,sz,o=struct.unpack_from('<QQI',d,k+32)
            if s=='__text': T=(a,sz,o)
            k+=80
    at+=n
print(segs); a0,sz,o=T; W=struct.unpack_from('<%dI'%(sz//4),d,o)
md=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM)
def dis(a,n):
    for i in md.disasm(d[o+a-a0:o+a-a0+4*n],a): print('  %x %s %s %s'%(i.address,d[o+i.address-a0:o+i.address-a0+4].hex(),i.mnemonic,i.op_str))
def lit(i,j,v):
    for k in range(i,j):
        w=W[k]
        if (w&0xff8003e0)==0xd2800000|0: pass
        if (w&0xffe0001f)==(0xd2800000|(v<<5))&0xffe0001f|0 and ((w>>5)&0xffff)==v: return k
        if (w&0xffc00000)==0x91000000 and ((w>>10)&0xfff)==v: return k
        if (w&0xffe00000)==0xd2800000 and ((w>>5)&0xffff)==v: return k
        if (w&0xffc00000)==0xf9400000 and (((w>>10)&0xfff)*8)==v: return k
        if (w&0xffe00c00)==0xf8400c00 and ((w>>12)&0x1ff)==v: return k
    return None
def isb(w): return (w&0x7e000000)==0x36000000 or (w&0x7e000000)==0x34000000
# pair: call vslot 0x188, branch, call vslot 0x1b8, branch within 40 insns
hits=[]
for i in range(len(W)-60):
    w=W[i]
    v=((w>>5)&0xffff) if (w&0xffe00000)==0xd2800000 else ((w>>10)&0xfff) if (w&0xffc00000)==0x91000000 else -1
    if v!=0x188: continue
    b=next((k for k in range(i+1,i+14) if isb(W[k])),None)
    if not b: continue
    for k in range(b+1,b+16):
        q=W[k]; v2=((q>>5)&0xffff) if (q&0xffe00000)==0xd2800000 else ((q>>10)&0xfff) if (q&0xffc00000)==0x91000000 else -1
        if v2==0x1b8: hits.append((i,b,k)); break
print(len(hits),'sites',[hex(a0+4*i) for i,_,_ in hits])
for i,b,k in hits: print('== site',hex(a0+4*i)); dis(a0+4*i-40,48)
print('== site2 noted'); dis(0x101123f38-60,60)
