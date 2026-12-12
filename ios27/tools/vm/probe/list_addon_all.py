import struct,sys
d=open(sys.argv[1],'rb').read(); i=d.find(b'NGPUADD2')
if i<0: print('NO NGPUADD2'); sys.exit()
cnt=struct.unpack_from('<I',d,i+8)[0]; o=i+24
for _ in range(cnt):
    nl,mode,size,packed=struct.unpack_from('<IIQQ',d,o); o+=24
    n=d[o:o+nl-1].decode(errors='replace'); o+=nl; o+=(8-o%8)%8; o+=packed; o+=(8-o%8)%8
    print(f'{size:>10}  {n}')
