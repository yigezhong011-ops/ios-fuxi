// 手电筒按钮（iOS 17.7，只载入 SpringBoard）：系统要先问相机服务有没有灯，相机没通就一直不可用。这里让 AVFlashlight 报告“有灯”，
// 亮度经 ShengAudio 的 9 号命令（控制型连接 type 1，不影响声音）交给内核。接法对照 Mrioosts UniXNU-fuxi 5847581；只改 AVFlashlight 一层，
// SBUIFlashlightController 仍走系统自己的流程。
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#include <objc/runtime.h>
#include <os/lock.h>
#include <stdio.h>
static os_unfair_lock gLock = OS_UNFAIR_LOCK_INIT;
static io_connect_t gConn;
static float gLevel;
static int gLast = -1;
static bool gDone;
static bool put(float level) {
    if (!(level > 0)) level = 0;
    if (level > 1) level = 1;
    uint64_t milli = (uint64_t)(level * 1000.0f + 0.5f);
    kern_return_t kr = KERN_SUCCESS;
    os_unfair_lock_lock(&gLock);
    if ((int)milli != gLast) {
        if (!gConn) {
            io_service_t s = IOServiceGetMatchingService(MACH_PORT_NULL, IOServiceMatching("ShengAudio"));
            kr = s ? IOServiceOpen(s, mach_task_self(), 1, &gConn) : KERN_FAILURE;
            if (s) IOObjectRelease(s);
            if (kr) gConn = 0;
        }
        if (gConn) kr = IOConnectCallScalarMethod(gConn, 9, &milli, 1, NULL, NULL);
        gLast = kr ? -1 : (int)milli;
    }
    os_unfair_lock_unlock(&gLock);
    if (kr) fprintf(stderr, "FuxiTorch: level %llu failed %#x\n", milli, kr);
    return kr == KERN_SUCCESS;
}
static bool change(id self, float level, NSError **error) {
    const bool ok = put(level);
    if (ok) {
        [self willChangeValueForKey:@"flashlightLevel"];
        gLevel = level;
        [self didChangeValueForKey:@"flashlightLevel"];
    } else if (error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:-1 userInfo:nil];
    return ok;
}
static BOOL yes(id s, SEL c) {(void)s; (void)c; return YES;}
static BOOL no(id s, SEL c) {(void)s; (void)c; return NO;}
static float level(id s, SEL c) {(void)s; (void)c; return gLevel;}
static id make(id s, SEL c) {(void)c; return s;}   // the real one asks the camera server and gives nil
static BOOL on(id s, SEL c, NSError **e) {(void)c; if (e) *e = nil; return change(s, gLevel > 0 ? gLevel : 0.5f, e);}
static void off(id s, SEL c) {(void)c; change(s, 0, NULL);}
static BOOL set(id s, SEL c, float v, NSError **e) {(void)c; if (e) *e = nil; return change(s, v < 0 ? 0 : v > 1 ? 1 : v, e);}
static void swap(Class k, const char *name, IMP to, int *n) {
    Method m = class_getInstanceMethod(k, sel_registerName(name));
    if (m) {class_replaceMethod(k, sel_registerName(name), to, method_getTypeEncoding(m)); ++*n;}
}
static void install(int round) {
    if (gDone) return;
    Class k = objc_getClass("AVFlashlight");
    if (!k) {fprintf(stderr, "FuxiTorch: AVFlashlight not loaded, round %d\n", round); return;}
    int n = 0;
    swap(object_getClass(k), "hasFlashlight", (IMP)yes, &n);
    swap(k, "init", (IMP)make, &n);
    swap(k, "isAvailable", (IMP)yes, &n);
    swap(k, "isOverheated", (IMP)no, &n);
    swap(k, "flashlightLevel", (IMP)level, &n);
    swap(k, "turnPowerOnWithError:", (IMP)on, &n);
    swap(k, "turnPowerOff", (IMP)off, &n);
    swap(k, "setFlashlightLevel:withError:", (IMP)set, &n);
    gDone = true;
    fprintf(stderr, "FuxiTorch: %d of 8 methods, round %d\n", n, round);
}
__attribute__((constructor)) static void start(void) {
    const char *p = getprogname();
    if (!p || strcmp(p, "SpringBoard")) return;
    install(0);
    for (int i = 1; i <= 3 && !gDone; ++i)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i * 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{install(i);});
}
