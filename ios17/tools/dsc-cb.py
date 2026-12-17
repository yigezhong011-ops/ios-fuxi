import mmap,glob,re,sys
pats=[p.encode() for p in sys.argv[1:]]
for f in sorted(glob.glob('/root/fuxi/ios17/dsc/dyld_shared_cache_arm64e*')):
    if 'linkedit' in f or f.endswith('.symbols'): continue
    with open(f,'rb') as h:
        m=mmap.mmap(h.fileno(),0,access=mmap.ACCESS_READ)
        for p in pats:
            for x in list(re.finditer(re.escape(p),m))[:6]:
                a=max(0,x.start()-260); b=m[a:x.end()+260]; print(f[-12:],hex(x.start()),[s.decode('latin1')[:70] for s in b.split(b'\0') if len(s)>3][:16])
