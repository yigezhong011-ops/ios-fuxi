// claude 12-16, own code (diagnostics): symres=1 names the shared-cache addresses that fuxi-tsim sampled on SpringBoard's main thread
// (24A446, unslid), 70 s after launch on a background queue. Objective-C methods come from the runtime, the rest from dladdr.
#include <objc/runtime.h>
#include <vector>
#include <algorithm>
static const uint64_t kFuxiSampled[] = {
#include "syms.inc"
};
extern "C" intptr_t _dyld_get_image_slide(const struct mach_header *mh);
static void fuxiNameSampled(void) {
    struct M { uintptr_t at; Class c; SEL s; bool meta; };
    std::vector<M> methods; const void *lastBase = nullptr; uintptr_t slide = 0;
    Dl_info di = {};
    void *known = dlsym(RTLD_DEFAULT, "CARenderServerStart");   // any shared-cache symbol gives the cache's one slide
    if (!known || !dladdr(ptrauth_strip(known, ptrauth_key_function_pointer), &di)) return;
    slide = (uintptr_t)_dyld_get_image_slide((const struct mach_header *)di.dli_fbase);
    for (uint64_t a : kFuxiSampled) {
        const uintptr_t at = (uintptr_t)a + slide;
        Dl_info d = {};
        if (!dladdr((void *)at, &d) || !d.dli_fbase) { os_log_error(OS_LOG_DEFAULT, "fuxi sym: %{public}llx ?", a); continue; }
        if (d.dli_fbase != lastBase) {
            lastBase = d.dli_fbase; methods.clear();
            unsigned n = 0; const char **names = objc_copyClassNamesForImage(d.dli_fname, &n);
            for (unsigned i = 0; i < n; ++i) {
                Class c = objc_getClass(names[i]);
                if (!c) continue;
                for (int meta = 0; meta < 2; ++meta) {
                    unsigned k = 0; Method *l = class_copyMethodList(meta ? object_getClass(c) : c, &k);
                    for (unsigned j = 0; j < k; ++j)
                        methods.push_back({(uintptr_t)ptrauth_strip((void *)method_getImplementation(l[j]), ptrauth_key_function_pointer), c, method_getName(l[j]), meta != 0});
                    free(l);
                }
            }
            free(names);
            std::sort(methods.begin(), methods.end(), [](const M &x, const M &y) { return x.at < y.at; });
        }
        auto it = std::upper_bound(methods.begin(), methods.end(), at, [](uintptr_t v, const M &m) { return v < m.at; });
        const char *img = strrchr(d.dli_fname, '/'); img = img ? img + 1 : d.dli_fname;
        const uintptr_t symAt = (uintptr_t)d.dli_saddr, metAt = it == methods.begin() ? 0 : (it - 1)->at;
        if (metAt && metAt >= symAt && at - metAt < 0x8000)
            os_log_error(OS_LOG_DEFAULT, "fuxi sym: %{public}llx %{public}s %{public}s[%{public}s %{public}s] +%lu", a, img, (it - 1)->meta ? "+" : "-",
                         class_getName((it - 1)->c), sel_getName((it - 1)->s), (unsigned long)(at - metAt));
        else
            os_log_error(OS_LOG_DEFAULT, "fuxi sym: %{public}llx %{public}s %{public}s +%lu", a, img, d.dli_sname ? d.dli_sname : "-", (unsigned long)(symAt ? at - symAt : 0));
        usleep(20000);   // one line at a time: the serial link drops bursts
    }
    os_log_error(OS_LOG_DEFAULT, "fuxi sym: done");
}
__attribute__((constructor)) static void fuxiSymres(void) {
    if (strcmp(getprogname(), "SpringBoard") || !fuxi_nm::bootArgSet("symres=1")) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 70 * NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ fuxiNameSampled(); });
}
