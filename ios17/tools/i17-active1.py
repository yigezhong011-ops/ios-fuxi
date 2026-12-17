import re,sys
for l in open(sys.argv[1],'rb').read().decode('latin1').splitlines():
    m=re.search(r'fuxi frames: (\d+) frames, gaps <=9:(\d+) <=17:(\d+) <=34:(\d+) <=50:(\d+) <=100:(\d+) >100:(\d+)',l)
    if m:
        n,a,b,c,d,e,f=map(int,m.groups())
        if n>=150: print(n,'moving fps %.0f on-time %.1f%% late1 %.1f%% 17-50 %d >50 %d'%(1000*(a+b+c+d)/(a*8.33+b*16.7+c*25+d*42),100*a/n,100*b/n,c+d,e+f))
