p='package/BootProcessProbe.c'; s=open(p).read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(a,s.count(a))
    s=s.replace(a,b)
SB='int32_t main_trap; int base; };'
NB='int32_t main_trap; int base; struct fuxi_tsim_prev *prev; };\nstruct fuxi_tsim_prev { int pid; uint64_t cpu; };   /* 1024 entries by pid, allocated by FuxiTouchProbe: kernel __DATA has no room */'
r('struct fuxi_tsim_busy { char name[18]','struct fuxi_tsim_prev;\nstruct fuxi_tsim_busy { char name[18]')
r(SB,NB)
r('void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base);\nstatic struct { int pid; uint64_t cpu; } gTsimPrev[1024];\n','void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base, struct fuxi_tsim_prev *prev);\n')
r('gTsimPrev[k]','out->prev[k]',5)
r('fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base)\n','fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base, struct fuxi_tsim_prev *prev)\n')
r('	out->base = base;\n','	out->base = base;\n	out->prev = prev;\n')
open(p,'w').write(s)
p='package/FuxiTouchProbe.cpp'; s=open(p).read()
r('struct fuxi_tsim_busy { char name[18]','struct fuxi_tsim_prev { int pid; uint64_t cpu; };\nstruct fuxi_tsim_busy { char name[18]')
r(SB,'int32_t main_trap; int base; struct fuxi_tsim_prev *prev; };')
r('void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base);','void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base, struct fuxi_tsim_prev *prev);')
r('static StallSample gStall[kStallSamples];\n','')
r('static BusySample gBusy[kStallSamples];   // same index as gStall; filled only while no flip arrives\n','''// Allocated at the first simulated tap, not static: kernel __DATA is full (the fileset layout refused ~20 KiB more).
struct StallStore { StallSample stall[kStallSamples]; BusySample busy[kStallSamples]; fuxi_tsim_prev prev[1024]; };
static StallStore *gStore;   // busy: same index as stall, filled only while no flip arrives
''')
r('static void stallSample(unsigned t, uint32_t flips) {\n','static void stallSample(unsigned t, uint32_t flips) {\n    if (!gStore && !(gStore = (StallStore *)IOMallocZeroData(sizeof(StallStore)))) return;\n')
r('BusySample &b = gBusy[gStallN];','BusySample &b = gStore->busy[gStallN];')
r('fuxi_tsim_busiest(&q, gBusyBase ? 0 : 1);','fuxi_tsim_busiest(&q, gBusyBase ? 0 : 1, gStore->prev);')
r('gStall[gStallN++] = s;','gStore->stall[gStallN++] = s;')
r('= gStall[i];','= gStore->stall[i];',3)
r('= gBusy[i];','= gStore->busy[i];')
r('if (gap < 100 || reports >= 60) return;','if (gap < 100 || reports >= 60 || !gStore) return;')
open(p,'w').write(s)
import re; print(re.findall(r'.*\b(?:gBusy|gStall)\b.*',s))
