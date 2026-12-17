import re,sys
R=re.compile(r'COACHZ qmi: host ch \d+ svc (0x\w+) cid \d+ type 0 msg (0x\w+) txn \d+ len (\d+)')
def s(f):
    r=set(); 
    for l in open(f,'rb').read().decode('latin1').splitlines():
        m=R.search(l)
        if m: r.add(m.groups())
    return r
n=sys.argv.index('--'); a=set.union(*map(s,sys.argv[1:n])); b=[s(f) for f in sys.argv[n+1:]]; i=set.intersection(*b)
print('in every second-group run, in no first-group run:',sorted(i-a))
