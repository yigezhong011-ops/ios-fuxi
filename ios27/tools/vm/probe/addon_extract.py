import struct,sys,zlib,os
d=open(sys.argv[1],'rb').read(); out=sys.argv[2]; want=set(sys.argv[3:])
i=d.find(b'NGPUADD2'); cnt=struct.unpack_from('<I',d,i+8)[0]; o=i+24
for _ in range(cnt):
    nl,mode,size,packed=struct.unpack_from('<IIQQ',d,o); o+=24
    n=d[o:o+nl-1].decode(errors='replace'); o+=nl; o+=(8-o%8)%8
    blob=d[o:o+packed]; o+=packed; o+=(8-o%8)%8
    if n in want:
        data=blob if packed==size else zlib.decompress(blob)
        p=os.path.join(out,n.replace('/','__')); open(p,'wb').write(data); print(n,len(data),'packed' if packed!=size else 'raw')
