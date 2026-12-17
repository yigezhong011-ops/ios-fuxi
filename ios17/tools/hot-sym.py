"""hot-sym.py LOG PID : find the cache slide from the image bases of "unixnu hot" lines, print each frame as image + unslid address"""
import struct,sys,re,collections
D='/root/fuxi/ios17/dsc/dyld_shared_cache_arm64e'; b=open(D,'rb').read(64<<20)
o,n=struct.unpack_from('<II',b,0x1c0); im={}
for i in range(n):
    a,_,_,p,_=struct.unpack_from('<QQQII',b,o+32*i); im[a]=b[p:b.index(b'\0',p)].decode().split('/')[-1]
R=re.compile(rb'unixnu hot pid (\d+) t(\w+) #(\d+) (0x\w+) base (0x\w+) ')
rows=[(int(p),t,int(k),int(a,16),int(x,16)) for p,t,k,a,x in R.findall(open(sys.argv[1],'rb').read())]; rows=[r for r in rows if r[0]==int(sys.argv[2])]
bases={r[4] for r in rows if 0x180000000<=r[4]<0x300000000}; c=collections.Counter(x-a for x in bases for a in im if 0<=x-a<(1<<31) and not (x-a)&0x3fff)
s,h=c.most_common(1)[0]; print('slide',hex(s),'matches',h,'of',len(bases))
for p,t,k,a,x in rows[:int(sys.argv[3]) if len(sys.argv)>3 else 999]:
    if k==0: print('-')
    print(k,im.get(x-s,'?'+hex(x)),hex(a-s))
