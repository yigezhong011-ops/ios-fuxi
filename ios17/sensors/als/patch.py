#!/usr/bin/env python3
"""als/patch.py：自动亮度（fuxisensors 位 256，默认关）。内核给虚拟光感服务登记同编号节点；转交程序先探路再建光感服务。"""
import pathlib
D = pathlib.Path('/mnt/e/DSH-Fuxi/dump/sens17/als')
def edit(name, reps):
    p = D / name; s = p.read_text()
    for a, b in reps:
        assert s.count(a) == 1, (name, a[:70], s.count(a)); s = s.replace(a, b)
    p.write_text(s, newline='\n')
edit('FuxiSpuClient.cpp', [
('#include <sys/proc.h>\n', '#include <sys/proc.h>\n#include <pexpert/pexpert.h>\n'),
('class FuxiSpuClient : public IOUserClient {', '''// iOS 17: CoreBrightness (-[CBABModuleiOS addHIDServiceClient:]) looks the light service's registry ID up with
// IOServiceGetMatchingService and drops the service when nothing is found, and a virtual HID service has no registry entry.
// Selector 8 (fuxisensors bit 256) registers plain nodes with the IDs fuxi-sensord names; the struct is never instantiated.
struct FuxiEntryID : public IOService {
    bool take(uint64_t id) {
        uint64_t *words = reinterpret_cast<uint64_t *>(reserved);   // IORegistryEntry::ExpansionData: fLock, fRegistryEntryID
        if (!words || words[1]) return false;                       // attach() gives an ID only when there is none
        words[1] = id;
        return true;
    }
};
enum {kAlsNodes = 8};

class FuxiSpuClient : public IOUserClient {'''),
('    uint32_t demand;\n', '''    uint32_t demand;
    IOService *nodes[kAlsNodes];
    void dropNodes() {
        for (IOService *&n : nodes) if (n) {n->terminate(); n->release(); n = nullptr;}
    }
    IOReturn makeNodes(uint64_t first) {
        unsigned bits = 0, up = 0;
        if (!PE_parse_boot_argn("fuxisensors", &bits, sizeof bits) || !(bits & 256)) return kIOReturnUnsupported;
        if (first >> 36 == 0) return kIOReturnBadArgument;          // never near the kernel's own IDs (from 1 << 32)
        IOService *provider = getProvider();
        if (!provider) return kIOReturnNotAttached;
        dropNodes();
        for (unsigned i = 0; i < kAlsNodes; ++i) {
            IOService *n = OSTypeAlloc(IOService);
            if (!n) break;
            if (!n->init() || !static_cast<FuxiEntryID *>(n)->take(first + i) || !n->attach(provider)) {n->release(); break;}
            n->setName("fuxi-als");
            n->registerService();
            nodes[i] = n; ++up;
        }
        printf("[fuxi-spu] als nodes %u from %#llx, first is %#llx\\n", up, (unsigned long long)first,
               nodes[0] ? (unsigned long long)nodes[0]->getRegistryEntryID() : 0ull);
        return up == kAlsNodes ? kIOReturnSuccess : kIOReturnNoResources;
    }
'''),
('        terminate();\n        return kIOReturnSuccess;', '        dropNodes();\n        terminate();\n        return kIOReturnSuccess;'),
('        if (selector == 7) {\n            args->scalarOutputCount = 0;', '        if (selector == 7 || selector == 8) {\n            args->scalarOutputCount = 0;'),
('            if (args->structureInputSize != 8 ||', '''            if (selector == 8) {
                uint64_t first = 0;
                args->structureOutputSize = 0;
                if (args->structureInputSize != 8 || !args->structureInput) return kIOReturnBadArgument;
                memcpy(&first, args->structureInput, sizeof first);
                return makeNodes(first);
            }
            if (args->structureInputSize != 8 ||'''),
])
edit('fuxi-sensord17.m', [
('static void publish(void)\n{', '''// iOS 17's CoreBrightness only takes a light service whose registry ID exists in the kernel. The ID of a virtual service is
// (connection << 16 | counter): an unused service tells the current one, the kernel registers the next 8, then the light comes up.
static CFTypeRef (*registryID)(Ref);
static uint64_t gAlsFirst;
static void (*serviceRemove)(Ref);
static bool gAls;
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
    printf("[fuxi-sensord] als probe id %#llx, kernel nodes %#x\\n", now, r);
    return true;
}
static void publish(void)
{'''),
('        gService[k] = serviceCreate(gClient, (__bridge', '        if (k == kLight && !prepareAls()) {all = false; continue;}\n        gService[k] = serviceCreate(gClient, (__bridge'),
('        all = all && gService[k];', '''        if (k == kLight && gAls && gService[k]) {
            const uint64_t id = idOf(gService[k]);
            printf("[fuxi-sensord] light id %#llx %s\\n", id, id - gAlsFirst < 8 ? "has a kernel node" : "has NO kernel node");
        }
        all = all && gService[k];'''),
('    SYM(vendorEvent,', '    SYM(registryID, "IOHIDServiceClientGetRegistryID");\n    SYM(serviceRemove, "IOHIDVirtualServiceClientRemove");\n    SYM(vendorEvent,'),
('        gWanted[kLight] = (bits & 0x88) == 0x88;', '        gAls = bits & 0x100; gWanted[kLight] = (bits & 0x88) == 0x88;'),
])
