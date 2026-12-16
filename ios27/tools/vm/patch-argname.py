import sys
p=sys.argv[1]
d=bytearray(open(p,'rb').read())
for pr in sys.argv[2:]:
    o,n=pr.split('=')
    o=o.encode()+b'\0'; n=n.encode().ljust(len(o),b'\0')
    c=d.count(o)
    assert c==1,(pr,c)
    i=d.find(o); d[i:i+len(o)]=n; print('patched',pr,hex(i))
open(p,'wb').write(d)
