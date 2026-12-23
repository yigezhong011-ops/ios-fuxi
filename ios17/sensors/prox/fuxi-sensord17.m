// SPDX-License-Identifier: MIT
// fuxi r404: the ambient light sensor and the compass (device motion) as virtual HID services, from user space.
//
// IOHIDEventDriver cannot parse ambient light, and the compass fusion (SensorsCompass.c, 21 KB) does not fit in the kernel image, so the
// kernel only streams (FuxiSpuClient selector 7) and this daemon publishes what iOS looks for:
//   0xff00/4        ambient light events, for CoreBrightness in backboardd (auto-brightness)
//   0xff0c/8 and /4 CMDeviceMotionReport::Compass, for locationd's CLCompass7 (heading)
// iOS 27's report is 108 bytes; its first 88 bytes are the layout of iOS 16 that SensorsCompass.c builds, the rest stays zero.
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#include <objc/message.h>
#include <dlfcn.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <time.h>
#include <unistd.h>
#include "SensorsCompass.h"
#include <fcntl.h>
#include <spawn.h>
#include <string.h>
#include <sys/sysctl.h>
#include <sys/wait.h>
extern char **environ;
static bool gWanted[4];
static char *gSelf;

typedef CFTypeRef Ref;
typedef struct {   // IOKit's callback table, version 2 (__IOHIDServiceClientCreateVirtual copies 0x38 bytes)
    int64_t version;
    void (*notify)(void *target, void *context, Ref service, uint32_t type, CFDictionaryRef property);
    bool (*setProperty)(void *target, void *context, Ref service, CFStringRef key, CFTypeRef value);
    CFTypeRef (*copyProperty)(void *target, void *context, Ref service, CFStringRef key);
    Ref (*copyEvent)(void *target, void *context, Ref service, uint32_t type, Ref matching, uint32_t options);
    int (*setOutputEvent)(void *target, void *context, Ref service, Ref event);
    Ref (*copyMatchingEvent)(void *target, void *context, Ref service, CFDictionaryRef matching);
} Callbacks;
static Ref (*clientCreate)(CFAllocatorRef, int type, CFDictionaryRef);
static void (*clientQueue)(Ref, dispatch_queue_t);
static void (*clientActivate)(Ref);
static void (*clientReset)(Ref, void (*)(void *, void *, Ref), void *, void *);
static Ref (*serviceCreate)(Ref, CFDictionaryRef, const Callbacks *, void *, void *);
static bool (*dispatchEvent)(Ref, Ref);
// backboardd 17.7 takes "object present" from bit 0x40 of the detection mask; IOHIDEventDriver's report parser only gives 0 or 1.
static Ref (*proxEvent)(CFAllocatorRef, uint64_t ts, uint16_t mask, uint32_t options);
static bool gProx, gNear, gProxSeen;
static Ref (*lightEvent)(CFAllocatorRef, uint64_t ts, uint32_t level, uint32_t options);
static Ref (*vendorEvent)(CFAllocatorRef, uint64_t ts, uint32_t page, uint32_t usage, uint32_t version, const uint8_t *, CFIndex, uint32_t options);

typedef struct {uint64_t ts; int32_t v[4]; int32_t acc; uint32_t type;} Sample;
typedef struct {uint32_t cursor, count, light, lightCount; Sample s[64];} Poll;
enum {kProx, kLight, kMotion, kMotion9, kServices, kReportBytes = 88};
static const uint16_t kPage[kServices] = {0xff00, 0xff00, 0xff0c, 0xff0c}, kUsage[kServices] = {8, 4, 8, 4};
static const char *const kName[kServices] = {"prox", "light", "motion", "motion9"};

static dispatch_queue_t gQueue;
static dispatch_source_t gTimer;
static io_connect_t gConnect;
static Ref gClient, gService[kServices];
static NSMutableDictionary *gProps[kServices];
static uint32_t gInterval[kServices], gDemand, gCursor, gLight, gLightSeen, gReports;
static uint64_t gLightAt, gPeriodMs, gSavedAt;
static SnsCompass gCompass;
static uint8_t gReport[kReportBytes];
static bool gHaveReport;
static int32_t gSavedBias[3];
static const char kBiasPath[] = "/private/var/db/fuxi-mag-bias.bin";

static void setPeriod(uint64_t ms)
{
    if (ms == gPeriodMs) return;
    gPeriodMs = ms;
    dispatch_source_set_timer(gTimer, dispatch_time(DISPATCH_TIME_NOW, 0), ms * NSEC_PER_MSEC, ms * NSEC_PER_MSEC / 10);
}
static Ref makeEvent(int k)
{
    if (k == kProx) return proxEvent(NULL, mach_absolute_time(), gNear ? 0x40 : 0, 0);
    if (k == kLight) return lightEvent(NULL, mach_absolute_time(), gLight, 0);
    return gHaveReport ? vendorEvent(NULL, mach_absolute_time(), kPage[k], kUsage[k], 0, gReport, sizeof gReport, 0) : NULL;
}
static void send(int k)
{
    Ref e = gService[k] ? makeEvent(k) : NULL;
    if (!e) return;
    dispatchEvent(gService[k], e);
    CFRelease(e);
}
static void updateDemand(void)
{
    uint32_t want = 0;
    for (int k = kMotion; k < kServices; ++k)
        if (gInterval[k] && (!want || gInterval[k] < want)) want = gInterval[k];
    if (!gDemand && want) {
        FILE *f = fopen(kBiasPath, "rb");
        uint8_t b[SNS_COMPASS_PERSIST_BYTES];
        sns_compass_init(&gCompass);
        sns_compass_set_mode(&gCompass, SNS_COMPASS_MODE_FUSION);
        const bool ok = f && fread(b, 1, sizeof b, f) == sizeof b && !sns_compass_decode_persisted_bias(b, gSavedBias);
        if (ok) sns_compass_load_persisted_mag_bias(&gCompass, gSavedBias);
        if (f) fclose(f);
        gHaveReport = false;
        printf("[fuxi-sensord] compass on, %u us, saved bias %d\n", want, ok);
    } else if (gDemand && !want) printf("[fuxi-sensord] compass off after %u reports\n", gReports);
    gDemand = want;
    setPeriod(want ? 20 : 250);
}
static void onNotify(void *t, void *c, Ref s, uint32_t type, CFDictionaryRef p) {(void)t; (void)c; (void)s; (void)type; (void)p;}
static bool onSet(void *t, void *c, Ref s, CFStringRef key, CFTypeRef value)
{
    (void)c; (void)s;
    const int k = (int)(intptr_t)t;
    static unsigned logged;
    if (logged++ < 40) printf("[fuxi-sensord] %s set %s = %.60s\n", kName[k], ((__bridge NSString *)key).UTF8String, [(__bridge id)value description].UTF8String);
    if (value) gProps[k][(__bridge NSString *)key] = (__bridge id)value;
    if (CFEqual(key, CFSTR("ReportInterval")) && [(__bridge id)value isKindOfClass:NSNumber.class]) {
        gInterval[k] = [(__bridge NSNumber *)value unsignedIntValue];
        if (k == kLight) {if (gLightSeen) send(kLight);} else if (k != kProx) updateDemand();
    }
    return true;
}
static CFTypeRef onCopy(void *t, void *c, Ref s, CFStringRef key)
{
    (void)c; (void)s;
    const int k = (int)(intptr_t)t;
    id v = gProps[k][(__bridge NSString *)key];
    static NSMutableSet *asked;
    if (!asked) asked = [NSMutableSet set];
    NSString *line = [NSString stringWithFormat:@"%s asks %@", kName[k], (__bridge NSString *)key];
    if (!v && asked.count < 60 && ![asked containsObject:line]) {[asked addObject:line]; printf("[fuxi-sensord] %s: none\n", line.UTF8String);}
    return v ? CFBridgingRetain(v) : NULL;
}
static Ref onEvent(void *t, void *c, Ref s, uint32_t type, Ref m, uint32_t o)
{
    (void)c; (void)s; (void)m; (void)o;
    const int k = (int)(intptr_t)t;
    return type == (k == kProx ? 14u : k == kLight ? 12u : 1u) ? makeEvent(k) : NULL;
}
static int onOutput(void *t, void *c, Ref s, Ref e) {(void)t; (void)c; (void)s; (void)e; return kIOReturnUnsupported;}
static Ref onMatching(void *t, void *c, Ref s, CFDictionaryRef m) {(void)c; (void)s; (void)m; return makeEvent((int)(intptr_t)t);}
static const Callbacks kCallbacks = {2, onNotify, onSet, onCopy, onEvent, onOutput, onMatching};

static bool openKernel(void)
{
    NSDictionary *match = @{@"IOPropertyMatch": @{@"Product": @"Pagani Orientation"}, @"IOProviderClass": @"IOHIDDevice"};
    static time_t next;
    if (time(NULL) < next) return false;
    next = time(NULL) + 10;
    io_service_t s = IOServiceGetMatchingService(0, (CFDictionaryRef)CFBridgingRetain(match));
    if (!s) return false;
    const kern_return_t r = IOServiceOpen(s, mach_task_self(), 0x61736864 /* 'ashd' */, &gConnect);
    IOObjectRelease(s);
    static unsigned logged;
    if (logged++ < 5) printf("[fuxi-sensord] kernel link %#x\n", r);
    return r == 0;
}
static void saveBias(void)
{
    int32_t b[3];
    uint8_t out[SNS_COMPASS_PERSIST_BYTES];
    const uint64_t t = clock_gettime_nsec_np(CLOCK_MONOTONIC) / NSEC_PER_SEC;
    if (t < gSavedAt + 10) return;
    gSavedAt = t;
    if (sns_compass_get_persistable_bias(&gCompass, b) || sns_compass_bias_drift_mut(b, gSavedBias) < 2000u || sns_compass_encode_persisted_bias(b, out)) return;
    FILE *f = fopen(kBiasPath, "wb");
    if (!f) return;
    if (fwrite(out, 1, sizeof out, f) == sizeof out) memcpy(gSavedBias, b, sizeof b);
    fclose(f);
}
static void poll(void)
{
    static Poll p;
    const uint32_t in[2] = {gDemand, gCursor};
    size_t n = sizeof p;
    if (!gConnect && !openKernel()) return;
    const kern_return_t r = IOConnectCallStructMethod(gConnect, 7, in, sizeof in, &p, &n);
    static unsigned failed;
    if (r || n < 16) {if (failed++ < 5) printf("[fuxi-sensord] poll %#x\n", r); return;}
    gCursor = p.cursor;
    const uint64_t t = clock_gettime_nsec_np(CLOCK_MONOTONIC) / NSEC_PER_MSEC;
    if (gProx) {
        const bool valid = p.light >> 30 & 1, near = p.light >> 31;
        p.light &= 0x3fffffffu;
        if (valid && (near != gNear || !gProxSeen)) {
            static unsigned logged;
            gNear = near; gProxSeen = true;
            if (logged++ < 60) printf("[fuxi-sensord] prox %s\n", near ? "near (0x40)" : "far");
            send(kProx);
        }
    }
    if (p.lightCount && (p.lightCount != gLightSeen || t - gLightAt >= 1000)) {   // the sensor reports changes; CoreBrightness's filter wants a rate
        static unsigned logged;
        if (p.light != gLight && logged++ < 20) printf("[fuxi-sensord] light %u\n", p.light);
        gLight = p.light; gLightSeen = p.lightCount; gLightAt = t;
        send(kLight);
    }
    bool fresh = false;
    for (uint32_t i = 0; gDemand && i < p.count && 16 + (i + 1) * sizeof(Sample) <= n; ++i) {
        const Sample *s = &p.s[i];
        int32_t heading = 0;
        switch (s->type) {
        case 1:
            sns_compass_set_accel(&gCompass, s->v);
            if (!sns_compass_build_report(&gCompass, gReport, &heading)) fresh = true;
            break;
        case 2: sns_compass_set_gyro_ts(&gCompass, s->v, s->ts); break;
        case 3: sns_compass_set_mag(&gCompass, s->v, s->acc); break;
        case 4: sns_compass_set_mag_cal(&gCompass, s->v, s->acc); break;
        case 5: sns_compass_set_rotv(&gCompass, (const uint32_t *)s->v, s->acc); break;
        default: break;
        }
    }
    if (!fresh) return;
    gHaveReport = true;
    for (int k = kMotion; k < kServices; ++k) if (gInterval[k]) send(k);
    if (++gReports % 250 == 1)
        printf("[fuxi-sensord] heading %d.%d mag %d raw %d %d %d bias src %d (%d %d %d) cal %d disturbed %d\n", gCompass.last_heading_mdeg / 1000,
               gCompass.last_heading_mdeg / 100 % 10, gCompass.last_mag_heading_mdeg / 1000, gCompass.mag_raw[0] >> 16, gCompass.mag_raw[1] >> 16,
               gCompass.mag_raw[2] >> 16, gCompass.active_bias_src, gCompass.active_bias[0] >> 16, gCompass.active_bias[1] >> 16,
               gCompass.active_bias[2] >> 16, gCompass.mag_cal_acc, gCompass.mag_disturbed);
    saveBias();
}
static void onReset(void *t, void *c, Ref client)
{
    (void)t; (void)c; (void)client;
    printf("[fuxi-sensord] HID server restarted\n");
    char *again[] = {gSelf, "again", NULL};   // same process, the bridge child stays
    sleep(3); execv(gSelf, again); exit(0);
}
// iOS 17's CoreBrightness only takes a light service whose registry ID exists in the kernel. The ID of a virtual service is
// (connection << 16 | counter): an unused service tells the current one, the kernel registers the next 8, then the light comes up.
static CFTypeRef (*registryID)(Ref);
static uint64_t gAlsFirst;
static void (*serviceRemove)(Ref);
static bool gAls, gWatch;
static uint64_t idOf(Ref s)
{
    id v = s ? (__bridge id)registryID(s) : nil;
    return [v isKindOfClass:NSNumber.class] ? [v unsignedLongLongValue] : 0;
}
static bool prepareAls(void)
{
    static int tries;
    if (!gAls || !registryID || !serviceRemove) return true;
    if (!gConnect && !openKernel()) return ++tries > 30;
    NSDictionary *p = @{@"PrimaryUsagePage": @0xff0c, @"PrimaryUsage": @0x7f, @"Product": @"Fuxi probe", @"Transport": @"SPU"};
    Ref probe = serviceCreate(gClient, (__bridge CFDictionaryRef)p, &kCallbacks, (void *)(intptr_t)kMotion, NULL);
    const uint64_t now = idOf(probe);
    if (probe) {serviceRemove(probe); CFRelease(probe);}
    gAlsFirst = now + 1;
    const kern_return_t r = now ? IOConnectCallStructMethod(gConnect, 8, &gAlsFirst, sizeof gAlsFirst, NULL, NULL) : -1;
    printf("[fuxi-sensord] als probe id %#llx, kernel nodes %#x\n", now, r);
    return true;
}
static void publish(void)
{
    if (!gClient) {
        gClient = clientCreate(NULL, 1 /* monitor */, NULL);
        if (!gClient) return;
        clientReset(gClient, onReset, NULL, NULL);
        clientQueue(gClient, gQueue);
        if (clientActivate) clientActivate(gClient);
    }
    bool all = true;
    for (int k = 0; k < kServices; ++k) {
        if (gService[k] || !gWanted[k]) continue;
        gProps[k] = [@{@"PrimaryUsagePage": @(kPage[k]), @"PrimaryUsage": @(kUsage[k]), @"Built-In": @YES, @"HIDDefaultBehavior": @YES,
                       @"DeviceUsagePairs": @[@{@"DeviceUsagePage": @(kPage[k]), @"DeviceUsage": @(kUsage[k])}], @"Transport": @"SPU",
                       @"Product": [NSString stringWithFormat:@"Fuxi %s", kName[k]], @"VendorID": @0, @"ProductID": @(0x200 + k),
                       @"ReportInterval": @0} mutableCopy];
        if (k == kProx) gProps[k][@"Placement"] = @1;
        if (k == kLight) {
            gProps[k][@"Orientation"] = @1;
            gProps[k][@"Placement"] = @1;
            gProps[k][@"SensorLocation"] = @1;
        }
        if (k == kLight && !prepareAls()) {all = false; continue;}
        gService[k] = serviceCreate(gClient, (__bridge CFDictionaryRef)gProps[k], &kCallbacks, (void *)(intptr_t)k, NULL);
        static unsigned logged;
        if (gService[k] || logged++ < 6) printf("[fuxi-sensord] service %s %s\n", kName[k], gService[k] ? "up" : "refused");
        if (k == kLight && gAls && gService[k]) {
            const uint64_t id = idOf(gService[k]);
            printf("[fuxi-sensord] light id %#llx %s\n", id, id - gAlsFirst < 8 ? "has a kernel node" : "has NO kernel node");
        }
        all = all && gService[k];
    }
    if (!all) return;
    dispatch_source_set_event_handler(gTimer, ^{@autoreleasepool {poll();}});
    setPeriod(250);
}
static void askBrightness(void)
{
    dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW);
    id c = [NSClassFromString(@"BrightnessSystemClient") new];
    for (NSString *key in @[@"BLControlAlsSupported", @"DisplayBrightnessAuto"]) {
        SEL s = NSSelectorFromString(@"copyPropertyForKey:");
        if (![c respondsToSelector:s]) break;
        CFTypeRef (*copy)(id, SEL, id) = (CFTypeRef (*)(id, SEL, id))[c methodForSelector:s];
        id v = CFBridgingRelease(copy(c, s, key));
        printf("[fuxi-sensord] %s = %.60s\n", key.UTF8String, [v description].UTF8String ?: "none");
    }
}
// Self-test images only (fuxisensors bit 512): what CoreBrightness makes of the light, every 5 s for 5 minutes.
static void watchBrightness(int left)
{
    static id c;
    static int gone;
    if (!c) c = [NSClassFromString(@"BrightnessSystemClient") new];
    SEL s = NSSelectorFromString(@"copyPropertyForKey:");
    if (!left || ![c respondsToSelector:s]) return;
    NSMutableString *line = [NSMutableString string];
    for (NSString *key in @[@"BLControlAlsSupported", @"DisplayBrightnessAuto", @"DisplayBrightness", @"DisplaySyncBrightnessTransactions"]) {
        CFTypeRef (*copy)(id, SEL, id) = (CFTypeRef (*)(id, SEL, id))[c methodForSelector:s];
        id v = CFBridgingRelease(copy(c, s, key));
        NSString *t = [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] ?: @"none";
        [line appendFormat:@" %@=%@", key, t.length > 150 ? [t substringToIndex:150] : t];
    }
    printf("[fuxi-sensord] watch %d lux %u%s\n", gone++, gLight, line.UTF8String);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{@autoreleasepool {watchBrightness(left - 1);}});
}

void fxSensorsStart(void)
{
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 40 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{@autoreleasepool {askBrightness(); if (gAls && gWatch) watchBrightness(60);}});
    void *h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
#define SYM(v, n) *(void **)&v = h ? dlsym(h, n) : NULL
    SYM(clientCreate, "IOHIDEventSystemClientCreateWithType");
    SYM(clientQueue, "IOHIDEventSystemClientSetDispatchQueue");
    SYM(clientActivate, "IOHIDEventSystemClientActivate");
    SYM(clientReset, "IOHIDEventSystemClientRegisterResetCallback");
    SYM(serviceCreate, "IOHIDVirtualServiceClientCreateWithCallbacks");
    SYM(dispatchEvent, "IOHIDVirtualServiceClientDispatchEvent");
    SYM(lightEvent, "IOHIDEventCreateAmbientLightSensorEvent");
    SYM(registryID, "IOHIDServiceClientGetRegistryID");
    SYM(serviceRemove, "IOHIDVirtualServiceClientRemove");
    SYM(proxEvent, "IOHIDEventCreateProximtyEvent");   // the system's own spelling
    SYM(vendorEvent, "IOHIDEventCreateVendorDefinedEvent");
#undef SYM
    const bool ok = clientCreate && clientQueue && clientReset && serviceCreate && dispatchEvent && lightEvent && vendorEvent && proxEvent;
    printf("[fuxi-sensord] start, HID interface %s\n", ok ? "found" : "missing");
    if (!ok) return;
    gQueue = dispatch_queue_create("org.unixnu.fuxi.sensord", DISPATCH_QUEUE_SERIAL);
    gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, gQueue);
    dispatch_source_set_event_handler(gTimer, ^{@autoreleasepool {publish();}});
    setPeriod(1000);
    dispatch_activate(gTimer);
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        const int c = open("/dev/console", O_WRONLY | O_NOCTTY);
        if (c >= 0) {dup2(c, 1); dup2(c, 2); if (c > 2) close(c);}
        setvbuf(stdout, NULL, _IOLBF, 0);
        gSelf = "/private/var/ngpu/lib/fuxi-gnss-bridge";
        pid_t kid = 0; int rc = 0;
        if (argc < 2 || strcmp(argv[1], "again")) {
            char *real[] = {"/private/var/ngpu/btd/fuxi-gnss-bridge", NULL};
            rc = posix_spawn(&kid, real[0], NULL, NULL, real, environ);
        }
        char args[1100] = " "; size_t n = sizeof args - 2; unsigned bits = 0;
        if (!sysctlbyname("kern.bootargs", args + 1, &n, NULL, 0)) {const char *p = strstr(args, " fuxisensors="); if (p) bits = (unsigned)strtoul(p + 13, NULL, 0);}
        gAls = bits & 0x100; gWatch = bits & 0x200; gProx = gWanted[kProx] = (bits & 0x18) == 0x18; gWanted[kLight] = (bits & 0x88) == 0x88; gWanted[kMotion] = gWanted[kMotion9] = (bits & 0x48) == 0x48;   // both go through the orientation device
        printf("[fuxi-sensord] ios17: bridge rc %d pid %d, sensors %#x light %d compass %d\n", rc, kid, bits, gWanted[kLight], gWanted[kMotion]);
        if (gWanted[kProx]) printf("[fuxi-sensord] proximity goes through the daemon\n");
        if (gWanted[kProx] || gWanted[kLight] || gWanted[kMotion]) fxSensorsStart();
        dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)kid, DISPATCH_PROC_EXIT, dispatch_get_global_queue(0, 0));
        if (kid > 0 && t) {dispatch_source_set_event_handler(t, ^{int st = 0; waitpid(kid, &st, WNOHANG); printf("[fuxi-sensord] bridge exited %d\n", st);}); dispatch_activate(t);}
        dispatch_main();
    }
}
