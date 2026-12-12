import struct,sys,zlib
d=open(sys.argv[1],'rb').read(); needles=[n.encode() for n in sys.argv[2:]]
i=d.find(b'NGPUADD2'); cnt=struct.unpack_from('<I',d,i+8)[0]; o=i+24
for _ in range(cnt):
    nl,mode,size,packed=struct.unpack_from('<IIQQ',d,o); o+=24
    n=d[o:o+nl-1].decode(errors='replace'); o+=nl; o+=(8-o%8)%8
    blob=d[o:o+packed]; o+=packed; o+=(8-o%8)%8
    try: data=blob if packed==size else zlib.decompress(blob)
    except Exception as e: print('ERR',n,e); continue
    hits=[x.decode() for x in needles if x in data]
    if hits: print(n, hits)
