import re,pathlib
D=pathlib.Path('/root/fuxi/ci17/.github/fuxi/i27-ipa')
(D/'FuxiIpa17.h').write_text('''/* Claude 2026-12-17: one switch for the five IPA steps (iOS 27: sheng-ipa-fw, fuxi-ipa-hs, fuxi-ipa-smp2p, sheng-ipa-hw,
 * fuxi-ipa-data, always set together). The boot arguments are at their 994-byte limit, so they are on; ipa17=0 turns all off. */
#ifndef FUXI_IPA17_H
#define FUXI_IPA17_H
#ifdef __cplusplus
extern "C" boolean_t PE_parse_boot_argn(const char *, void *, int);
#else
extern int PE_parse_boot_argn(const char *, void *, int);
#endif
static inline int fuxi_ipa17_arg(void *value, int size)
{
    unsigned on = 1;
    (void)size;
    if (!PE_parse_boot_argn("ipa17", &on, sizeof on)) on = 1;
    *(unsigned *)value = on ? 1u : 0u;
    return 1;
}
#endif
''')
names='sheng-ipa-fw|fuxi-ipa-hs|fuxi-ipa-smp2p|sheng-ipa-hw|fuxi-ipa-data'; tot=0
for f in D.iterdir():
    if f.suffix not in('.c','.h','.cpp') or f.name=='FuxiIpa17.h': continue
    s=f.read_text(); s,n=re.subn(r'PE_parse_boot_argn\("(?:%s)", '%names,'fuxi_ipa17_arg(',s)
    if n:
        # after the last top-level #include
        m=[x for x in re.finditer(r'^#include .*\n',s,re.M) if x.start()<6000][-1]
        s=s[:m.end()]+'#include "FuxiIpa17.h"\n'+s[m.end():]; print(f.name,n); tot+=n
    if f.name=='fuxi_ipa_data.h':
        assert s.count('uint32_t txs = 1u;')==1; s=s.replace('uint32_t txs = 1u;','uint32_t txs = 0u; /* bb8 on iOS 27: 1 killed the modem after 90 s of uplink */')
    f.write_text(s)
print(tot)
