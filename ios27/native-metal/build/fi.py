import re,os
H=os.path.expanduser('~/nm/')
p=[l[1:] for l in open(H+'kgop.patch').read().split('\n') if l.startswith('+') and not l.startswith('+++')]
def at(s,frm=0): return next(i for i in range(frm,len(p)) if p[i].startswith(s))
a=at('IOReturn nativeSendAsyncResult')-1
assert p[a]=='#if defined(NATIVE_LEGACY_FRAME_INFO)'
A=p[a:at('#endif',a)+1]
b=at('    // The family calls this as the current swap completes')
raw=open(H+'kgop.patch').read().split('\n'); q=next(i for i,l in enumerate(raw) if l.startswith('+    // The family calls this as the current')); B=[]
while raw[q].startswith('+'): B.append(raw[q][1:]); q+=1
assert 'collectCompletionReports(uint32_t swapID' in '\n'.join(B) and 'setFrameInfoNotificationState' in '\n'.join(B)
sw='''// fuxi 12-16: ported from Kerfand/UniXNU-fuxi 041cb5756 (r394). lfi=0 turns the notifications off, for a comparison with one image.
static bool nativeFrameInfoEnabled() {
    static int cached=-1;
    if(cached<0) {
        static const char kArg[] __attribute__((section("__DATA_CONST,__const")))="lfi";
        unsigned v=1;PE_parse_boot_argn(kArg,&v,sizeof v);
        cached=v?1:0;
    }
    return cached!=0;
}'''.split('\n')
A[-1:]=sw+['#endif']
F=H+'gop/NativeLegacyDisplay.cpp'; s=open(F).read()
def r(o,n):
    global s
    assert s.count(o)==1,(s.count(o),o[:80]); s=s.replace(o,n)
r('class NativeLegacyDisplay;\nstatic NativeLegacyDisplay *gDirectDisplay','\n'.join(A)+'\nclass NativeLegacyDisplay;\nstatic NativeLegacyDisplay *gDirectDisplay')
r('        const uint64_t confirmedTime=pending?0:latchNow;\n','''#if defined(NATIVE_LEGACY_FRAME_INFO)
        const uint64_t confirmedTime=pending?0:(nativeFrameInfoEnabled()?latchClock.observe(latchNow,vsyncInterval):latchNow);
#else
        const uint64_t confirmedTime=pending?0:latchNow;
#endif
''')
r('''#else
    IOReturn collectCompletionReports(uint32_t,void *,uint32_t *count,uint32_t) override {''','#elif defined(NATIVE_LEGACY_FRAME_INFO)\n'+'\n'.join(B)+'''
#else
    IOReturn collectCompletionReports(uint32_t,void *,uint32_t *count,uint32_t) override {''')
r('''        return kIOReturnSuccess;
#else
        (void)index;
''','''        return kIOReturnSuccess;
#elif defined(NATIVE_LEGACY_FRAME_INFO)
        if(!nativeFrameInfoEnabled())return kIOReturnUnsupported;
        static const char *const keys[3]={"Presentation_time","Presentation_delta","Requested_presentation"};
        *count=3;
        if(index>=3)return kIOReturnBadArgument;
        strlcpy(key,keys[index],64);
        return kIOReturnSuccess;
#else
        (void)index;
''')
open(F,'w').write(s)
F=H+'wt/package/GpuPowerProbe.cpp'; s=open(F).read()
r('        if (&fuxi_vblank_irq_count) printf("[fuxi-vblank]','''        if (&native_legacy_frame_info[0]) {   // fuxi 12-16: frame info notifications (lfi=0: off)
            const volatile uint32_t *fi = native_legacy_frame_info;
            printf("[fuxi-frame-info] clients %u mask %x swaps %u sent %u err %x period %u ns over %u us restarts %u\\n", fi[0], fi[1], fi[2], fi[3],
                   fi[4], fi[5], fi[6], fi[7]);
        }
        if (&fuxi_vblank_irq_count) printf("[fuxi-vblank]''')
m=re.search(r'^extern "C".*native_legacy_direct\[\].*\n',s,re.M); assert m,'decl'
s=s[:m.end()]+'extern "C" volatile uint32_t native_legacy_frame_info[8] __attribute__((weak));\n'+s[m.end():]
open(F,'w').write(s)
