// SPDX-License-Identifier: BSD-2-Clause-Patent
// fuxi r392: the user client CoreMotion opens above the orientation service (HID usage 0x20/0x8a). CLOrientationNotifier takes the
// service's grandparent (our virtual IOHIDDevice, NativeHidInput sensor mode 6), loads the AppleSPULib plug-in named by its
// IOCFPlugInTypes and opens user client type 'ashd'. Selectors 4 (open) and 5 (close) succeed; 6 (command) is accepted and
// followed by the current orientation again. r397: the 1-byte command wants the last orientation back in 10 bytes: the command byte,
// the orientation, and the 8-byte timestamp of the same clock as the events; any other length reads as "No reply". The build takes the static initializer out; HidInputProbe.cpp runs it.
#include <IOKit/IOService.h>
#include <IOKit/IOUserClient.h>
#include <IOKit/IOLib.h>
#include <sys/proc.h>
#include <pexpert/pexpert.h>

extern "C" void fuxi_sensors_hid_orientation_replay(void);
extern "C" int fuxi_sensors_hid_orientation_last(uint8_t reply[9]);
extern "C" void proc_selfname(char *buf, int size);
// r404: selector 7, root only, for fuxi-sensord: in {compass interval us (0 = off), cursor}; out {cursor, samples, light level,
// light count} and the recorded compass samples (SensorsCompassStub.c). The compass streams stop with the client.
struct fuxi_compass_sample {uint64_t ts; int32_t v[4]; int32_t acc; uint32_t type;};
extern "C" uint32_t fuxi_compass_ring_read(uint32_t *cursor, struct fuxi_compass_sample *out, uint32_t max);
extern "C" void fuxi_sensors_compass_demand(uint32_t interval_us);
extern "C" void fuxi_sensors_light(uint32_t out[2]);
extern "C" uint32_t fuxi_sensors_near(void);   // bit 31: a proximity sample came, bit 0: near
extern "C" uid_t kauth_getuid(void);

// iOS 17: CoreBrightness (-[CBABModuleiOS addHIDServiceClient:]) looks the light service's registry ID up with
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

class FuxiSpuClient : public IOUserClient {
    OSDeclareDefaultStructors(FuxiSpuClient)
public:
    uint32_t demand;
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
        printf("[fuxi-spu] als nodes %u from %#llx, first is %#llx\n", up, (unsigned long long)first,
               nodes[0] ? (unsigned long long)nodes[0]->getRegistryEntryID() : 0ull);
        return up == kAlsNodes ? kIOReturnSuccess : kIOReturnNoResources;
    }
    IOReturn clientClose() override {
        if (demand) {demand = 0; fuxi_sensors_compass_demand(0);}
        dropNodes();
        terminate();
        return kIOReturnSuccess;
    }
    IOReturn externalMethod(uint32_t selector, IOExternalMethodArguments *args, IOExternalMethodDispatch *, OSObject *, void *) override {
        uint32_t word = 0;
        if (args->structureInput) memcpy(&word, args->structureInput, args->structureInputSize < 4 ? args->structureInputSize : 4);
        const uint32_t room = args->structureOutput ? args->structureOutputSize : 0;
        if (selector == 7 || selector == 8) {
            args->scalarOutputCount = 0;
            // iOS 17: BlueTool starts the daemon as a normal user, so its signed entitlement counts as well
            if (kauth_getuid() != 0) {
                OSObject *held = IOUserClient::copyClientEntitlement(current_task(), "org.unixnu.fuxi.sensord");
                const bool ok = held == kOSBooleanTrue;
                OSSafeReleaseNULL(held);
                if (!ok) return kIOReturnNotPrivileged;
            }
            if (selector == 8) {
                uint64_t first = 0;
                args->structureOutputSize = 0;
                if (args->structureInputSize != 8 || !args->structureInput) return kIOReturnBadArgument;
                memcpy(&first, args->structureInput, sizeof first);
                return makeNodes(first);
            }
            if (args->structureInputSize != 8 || !args->structureInput || !args->structureOutput || room < 16 + sizeof(fuxi_compass_sample))
                return kIOReturnBadArgument;
            uint32_t in[2], *out = (uint32_t *)args->structureOutput;
            memcpy(in, args->structureInput, sizeof in);
            if (in[0] != demand) {demand = in[0]; fuxi_sensors_compass_demand(demand);}
            out[0] = in[1];
            out[1] = fuxi_compass_ring_read(&out[0], (fuxi_compass_sample *)(void *)(out + 4), (room - 16) / (uint32_t)sizeof(fuxi_compass_sample));
            fuxi_sensors_light(out + 2);
            static int prox = -1;   // fuxisensors bit 16: bits 30 (valid) and 31 (near) of the light level carry proximity
            if (prox < 0) {unsigned bits = 0; prox = PE_parse_boot_argn("fuxisensors", &bits, sizeof bits) && (bits & 16);}
            if (prox) {
                const uint32_t near = fuxi_sensors_near();
                out[2] = (out[2] & 0x3fffffffu) | (near >> 31) << 30 | (near & 1u) << 31;
            }
            args->structureOutputSize = 16 + out[1] * (uint32_t)sizeof(fuxi_compass_sample);
            return kIOReturnSuccess;
        }
        static uint32_t logged;
        if (__atomic_fetch_add(&logged, 1u, __ATOMIC_RELAXED) < 24u) {
            char name[20] = {};
            proc_selfname(name, sizeof name);
            printf("[fuxi-spu] %s sel %u scalars %u (%#llx) in %u (%#x) out %u\n", name, selector, args->scalarInputCount,
                   args->scalarInputCount ? (unsigned long long)args->scalarInput[0] : 0ull, args->structureInputSize, word,
                   args->structureOutputSize);
        }
        if (args->structureOutput && args->structureOutputSize) bzero(args->structureOutput, args->structureOutputSize);
        args->scalarOutputCount = 0;
        args->structureOutputSize = 0;
        if (selector < 4 || selector > 6) return kIOReturnUnsupported;
        if (selector == 6) {
            uint8_t last[9];
            if (args->structureInputSize == 1 && room >= 10 && fuxi_sensors_hid_orientation_last(last)) {
                uint8_t *out = (uint8_t *)args->structureOutput;
                out[0] = (uint8_t)word;
                memcpy(out + 1, last, sizeof last);
                args->structureOutputSize = 10;
            }
            fuxi_sensors_hid_orientation_replay();
        }
        return kIOReturnSuccess;
    }
};
OSDefineMetaClassAndStructors(FuxiSpuClient, IOUserClient)

extern "C" IOReturn fuxi_spu_client_open(IOService *provider, task_t task, void *security, UInt32 type, OSDictionary *properties,
                                         IOUserClient **handler) {
    FuxiSpuClient *client = OSTypeAlloc(FuxiSpuClient);
    if (!client) return kIOReturnNoMemory;
    if (!client->initWithTask(task, security, type, properties) || !client->attach(provider)) {client->release(); return kIOReturnError;}
    if (!client->start(provider)) {client->detach(provider); client->release(); return kIOReturnError;}
    *handler = client;
    return kIOReturnSuccess;
}
