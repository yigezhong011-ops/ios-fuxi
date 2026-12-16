# Read-only (Claude 12-11): find the shouldBoot prologue bytes in every DSC subcache; print file name and offset. Text only.
import glob, os
pat = bytes.fromhex('28f60cf008211f91' + '08c1bf38')   # adrp x8 / add x8 / ldaprb w8,[x8] (24A446 shouldBoot)
for f in sorted(glob.glob(os.path.expanduser('~/ci/dsc/dyld_shared_cache_arm64e*'))):
    if os.path.getsize(f) < 1 << 20: continue
    d = open(f, 'rb').read()
    i = d.find(pat); hits = []
    while i >= 0 and len(hits) < 4:
        hits.append(hex(i)); i = d.find(pat, i + 1)
    if hits: print(os.path.basename(f), hits)
print('done')
