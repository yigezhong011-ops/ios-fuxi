#!/usr/bin/env python3
"""amp12-sensors.py WS [--apply]：iOS 17 传感器（来源 Kerfand UniXNU-fuxi main f7cdb4b）。fuxisensors=0 默认全关；port/ 里的文件另外拷进 device/package。"""
import sys, pathlib
ws = pathlib.Path(sys.argv[1]); P = ws / 'device/package'; S = ws / 'device-ios17/scripts'; out = {}
def edit(path, reps):
    s = out.get(path) or path.read_text()
    for a, b in reps:
        assert s.count(a) == 1, (path.name, a[:80], s.count(a)); s = s.replace(a, b)
    out[path] = s
edit(P / 'ShengAdsp.h', [('#define SHENG_ADSP_MAX_MESSAGE 512u', '#define SHENG_ADSP_MAX_MESSAGE 560u')])
edit(P / 'QcomQrtr.h', [
 ('#define QCOM_QRTR_MAX_LOCAL 8u ', '#define QCOM_QRTR_MAX_LOCAL 20u '),
 ('    struct {uint32_t service, instance, port; QcomQrtrReceive receive; void *context;} local[QCOM_QRTR_MAX_LOCAL];',
  '    struct {uint32_t service, instance, port; QcomQrtrReceive receive; void *context; uint32_t client;} local[QCOM_QRTR_MAX_LOCAL];   /* client: not announced */\n'
  '    uint32_t remote_generation;                       /* counts changes of the remote services */\n'
  '    int resume_ours;                                  /* RESUME_TX names our own node and port (sensors) */'),
 ('void qcom_qrtr_start(QcomQrtr *q);', 'void qcom_qrtr_start(QcomQrtr *q);\n/* A local client-only port, not announced. 0, or -1 when full or taken. */\nint qcom_qrtr_add_client(QcomQrtr *q, uint32_t port, QcomQrtrReceive receive, void *context);')])
q = (P / 'QcomQrtr.c').read_text()
edit(P / 'QcomQrtr.c', [
 ('#define MAX_PACKET 512u', '#define MAX_PACKET 560u'),
 ('int qcom_qrtr_lookup(QcomQrtr *q,', '''int qcom_qrtr_add_client(QcomQrtr *q, uint32_t port, QcomQrtrReceive receive, void *context)
{
    if (q->local_count == QCOM_QRTR_MAX_LOCAL || !port || port == QCOM_QRTR_PORT_CTRL || !receive) return -1;
    for (uint32_t k = 0; k < q->local_count; ++k) if (q->local[k].port == port) return -1;
    const unsigned i = q->local_count++;
    q->local[i].service = 0; q->local[i].instance = 0; q->local[i].port = port; q->local[i].client = 1;
    q->local[i].receive = receive; q->local[i].context = context;
    return 0;
}

int qcom_qrtr_lookup(QcomQrtr *q,'''),
 ('        if (add) {q->remote[i].service = service; q->remote[i].instance = instance; return;}', '        q->remote_generation++;\n        if (add) {q->remote[i].service = service; q->remote[i].instance = instance; return;}'),
 ('            const uint32_t words[4] = {src_node, src_port, 0, 0};\n            if (!control(q, QCOM_QRTR_RESUME_TX, words)) q->resumes_sent++;',
  '''            if (q->resume_ours) {
                uint8_t pkt[CTRL_BYTES] = {0};
                put32(pkt, QCOM_QRTR_RESUME_TX); put32(pkt + 4, q->local_node); put32(pkt + 8, dst_port);
                if (!emit(q, QCOM_QRTR_RESUME_TX, QCOM_QRTR_PORT_CTRL, src_node, QCOM_QRTR_PORT_CTRL, pkt, sizeof pkt)) q->resumes_sent++;
            } else {
            const uint32_t words[4] = {src_node, src_port, 0, 0};
            if (!control(q, QCOM_QRTR_RESUME_TX, words)) q->resumes_sent++;
            }'''),
 ('        for (unsigned i = 0; i < q->local_count; ++i) announce(q, i);', '        for (unsigned i = 0; i < q->local_count; ++i) if (!q->local[i].client) announce(q, i);')])
# 新增一个服务、断开时也要计数：找 remote_count++ 与 BYE
s = out[P / 'QcomQrtr.c']; print('remote_count 改动点', [l.strip()[:90] for l in s.splitlines() if 'remote_count' in l and ('++' in l or '--' in l or '= 0' in l)])
s = s.replace('q->remote_count++', '(q->remote_generation++, q->remote_count++)'); assert s.count('q->remote_count = 0;') == 1; s = s.replace('q->remote_count = 0;', 'q->remote_count = 0; q->remote_generation++;'); out[P / 'QcomQrtr.c'] = s
edit(P / 'ShengQrtr.c', [
 ('static QcomQrtr gQrtr;\nstatic ShengAdspChannel *gChannel;\n', '''static QcomQrtr gQrtr;
static ShengAdspChannel *gChannel;
/* fuxi amp12 (sensors, fuxisensors=N): the router is also called from the sensors thread, so it gets a lock, only when they are on. */
#include "FuxiSnsQrtr.h"
#include <kern/locks.h>
#include <pexpert/pexpert.h>
extern lck_mtx_t *IOLockAlloc(void);
static lck_mtx_t *gLock;
static struct {ShengQrtrServerNotify notify; void *context;} gWatch;
static void qrtrLock(void) {if (gLock) lck_mtx_lock(gLock);}
static void qrtrUnlock(void) {if (gLock) lck_mtx_unlock(gLock);}
'''),
 ('    (void)context;\n    qcom_qrtr_receive(&gQrtr, data, length);\n    counters();\n', '''    (void)context;
    qrtrLock();
    const uint32_t before = gQrtr.remote_generation;
    qcom_qrtr_receive(&gQrtr, data, length);
    counters();
    const int changed = before != gQrtr.remote_generation;
    qrtrUnlock();
    if (changed && gWatch.notify) gWatch.notify(gWatch.context);
'''),
 ('    (void)context;\n    if (up) {\n        native_qrtr_stats[10]++;', '    (void)context;\n    qrtrLock();\n    gQrtr.remote_generation++;\n    if (up) {\n        native_qrtr_stats[10]++;'),
 ('        native_qrtr_stats[11]++;\n        native_qrtr_stats[0] = 1;\n    }\n    counters();\n', '        native_qrtr_stats[11]++;\n        native_qrtr_stats[0] = 1;\n        if (gLock) gQrtr.remote_count = 0;\n    }\n    counters();\n    qrtrUnlock();\n    if (gWatch.notify) gWatch.notify(gWatch.context);\n'),
 ('    gChannel = sheng_adsp_channel("IPCRTR", 1024, 8, 0, &client, NULL);\n', '''    unsigned sensors = 0;
    if (PE_parse_boot_argn("fuxisensors", &sensors, sizeof sensors) && sensors) {gLock = IOLockAlloc(); gQrtr.resume_ours = 1;}
    gChannel = gLock ? sheng_adsp_channel("IPCRTR", 2048, 12, 0, &client, NULL) : sheng_adsp_channel("IPCRTR", 1024, 8, 0, &client, NULL);
'''),
 ('QcomQrtr *sheng_qrtr_get(void)\n', '''/* ---- the sensors' client ports (FuxiSnsQrtr.h) ---- */
struct ShengQrtrPort {uint32_t port; ShengQrtrReceive receive; void *context;};
static struct ShengQrtrPort gSnsPorts[10];
static uint32_t gSnsCount;
static void snsReceive(void *context, QcomQrtr *q, uint32_t port, uint32_t node, uint32_t from, const uint8_t *data, uint32_t length)
{
    (void)q; (void)port;
    struct ShengQrtrPort *p = context;
    p->receive(p->context, node, from, data, length);
}
int fuxi_sns_qrtr_ready(void) {return gLock && gChannel;}
ShengQrtrPort *fuxi_sns_qrtr_open_client(ShengQrtrReceive receive, void *context)
{
    if (!receive || !gLock || !gChannel) return NULL;
    struct ShengQrtrPort *p = NULL;
    qrtrLock();
    if (gSnsCount < sizeof gSnsPorts / sizeof gSnsPorts[0]) {
        p = &gSnsPorts[gSnsCount];
        p->port = 0x100 + gSnsCount; p->receive = receive; p->context = context;
        if (qcom_qrtr_add_client(&gQrtr, p->port, snsReceive, p)) p = NULL; else gSnsCount++;
    }
    qrtrUnlock();
    return p;
}
uint32_t fuxi_sns_qrtr_port_number(const ShengQrtrPort *port) {return port ? port->port : 0;}
int fuxi_sns_qrtr_send(ShengQrtrPort *port, uint32_t node, uint32_t dst_port, const void *data, uint32_t length)
{
    if (!port || !data || !length) return -1;
    qrtrLock();
    const int rc = qcom_qrtr_send_data(&gQrtr, port->port, node, dst_port, (const uint8_t *)data, length);
    counters();
    qrtrUnlock();
    return rc;
}
int fuxi_sns_qrtr_find_service(uint32_t service, uint32_t *node, uint32_t *port, uint32_t *instance, uint32_t *generation)
{
    qrtrLock();
    const int i = qcom_qrtr_find_remote(&gQrtr, service);
    if (i >= 0) {*node = gQrtr.remote[i].node; *port = gQrtr.remote[i].port; *instance = gQrtr.remote[i].instance;}
    if (generation) *generation = gQrtr.remote_generation;
    qrtrUnlock();
    return i >= 0;
}
int fuxi_sns_qrtr_watch(ShengQrtrServerNotify notify, void *context)
{
    if (!notify || gWatch.notify) return -1;
    gWatch.context = context;
    __atomic_store_n(&gWatch.notify, notify, __ATOMIC_RELEASE);
    return 0;
}

QcomQrtr *sheng_qrtr_get(void)
''')])
# 发布传感器设备
edit(P / 'HidInputProbe.cpp', [
 ('extern "C" IOService *native_hid_touch_allocate(void);\n', '''extern "C" IOService *native_hid_touch_allocate(void);
// fuxi amp12: the ADSP sensors (fuxisensors=N, default 0). bits 0-1 mode, 4 file service, 8 orientation, 64 compass, 128 light.
#include <libkern/c++/OSUnserialize.h>
extern "C" void fuxi_spu_client_static_init(void) __asm__("__GLOBAL__sub_I_FuxiSpuClient.cpp");
extern "C" IOService *native_hid_sensor_allocate(int kind);
extern "C" uint32_t sns_hid_personalities(uint32_t mask, char *out, uint32_t capacity);
extern "C" void fuxi_sensors_start(void);
extern "C" int fuxi_sns_qrtr_ready(void);
static unsigned sensorBits(void) {unsigned v = 0; return PE_parse_boot_argn("fuxisensors", &v, sizeof v) ? v : 0;}
static void sensorsThread(void *, wait_result_t) {
    for (int i = 0; i < 600 && !fuxi_sns_qrtr_ready(); ++i) IOSleep(100);
    fuxi_sensors_start();
    thread_terminate(current_thread());
}
static bool sensorHasDriver(IORegistryEntry *parent, unsigned depth) {
    OSIterator *it = depth ? parent->getChildIterator(gIOServicePlane) : nullptr;
    bool found = false;
    while (it && !found) {
        OSObject *child = it->getNextObject();
        if (!child) break;
        IORegistryEntry *entry = OSDynamicCast(IORegistryEntry, child);
        if (entry) found = entry->metaCast("IOHIDEventDriver") || sensorHasDriver(entry, depth - 1);
    }
    OSSafeReleaseNULL(it);
    return found;
}
static void publishSensors(IOService *resource) {
    const unsigned bits = sensorBits();
    const unsigned mask = 0x17 | ((bits & 8) ? 0x40 : 0);   // accel, gyro, mag, proximity; orientation only with bit 3
    if (char *xml = (char *)IOMallocData(8192)) {
        OSString *err = nullptr;
        OSObject *o = sns_hid_personalities(mask, xml, 8192) ? OSUnserializeXML(xml, &err) : nullptr;
        OSArray *a = OSDynamicCast(OSArray, o);
        const bool added = a && gIOCatalogue->addDrivers(a, true);
        printf("[sensors] personalities %u added %d %s\\n", a ? a->getCount() : 0, added, err ? err->getCStringNoCopy() : "");
        OSSafeReleaseNULL(o); OSSafeReleaseNULL(err);
        IOFreeData(xml, 8192);
    }
    IOService *nodes[7] = {};
    unsigned up = 0, drivers = 0;
    for (int kind = 0; kind < 7; ++kind) {
        if (!(mask & (1u << kind))) continue;
        IOService *s = native_hid_sensor_allocate(kind);
        if (!s) continue;
        const bool attached = s->metaCast("IOHIDDevice") && s->init() && s->attach(resource);
        if (attached && s->start(resource)) {up |= 1u << kind; nodes[kind] = s; continue;}
        if (attached) s->detach(resource);
        s->release();
    }
    IOSleep(1000);
    for (int kind = 0; kind < 7; ++kind) if (nodes[kind] && sensorHasDriver(nodes[kind], 4)) drivers |= 1u << kind;
    printf("[sensors] hid devices %#x event drivers %#x\\n", up, drivers);
    thread_t thread = nullptr;
    if (kernel_thread_start(sensorsThread, nullptr, &thread) == KERN_SUCCESS) thread_deallocate(thread);
}
'''),
 ('                native_hid_static_init();native_hid_input_meta_status=', '                native_hid_static_init();if(sensorBits())fuxi_spu_client_static_init();native_hid_input_meta_status='),
 ('                    // The offline devices live for this bounded boot. Its\n', '                    if(started && sensorBits())publishSensors(resource);\n                    // The offline devices live for this bounded boot. Its\n')])
# 虚拟输入设备的传感器模式（在 iOS 17 副本上改）
edit(S / 'build-ios17-hid-input.py', [
 ("         181: ('IOReturn', 'handleReport', 'IOMemoryDescriptor *,unsigned,IOOptionBits', '', '')}", "         181: ('IOReturn', 'handleReport', 'IOMemoryDescriptor *,unsigned,IOOptionBits', '', ''),\n         183: ('IOReturn', 'setReport', 'IOMemoryDescriptor *,unsigned,IOOptionBits', '', '')}   # fuxi amp12: 0xad83 at 183, checked"),
 ("SRC.write_text('// ios17 copy", r'''# fuxi amp12: the sensor mode (from Kerfand's build-fuxi-touch-hid-27.py, r353..r396); only native_hid_sensor_allocate turns it on.
for old, new in (
    ('class NativeHidInput : public IOHIDDevice {', """extern "C" const uint8_t *fuxi_sensor_descriptor(int kind,size_t *length);
extern "C" void fuxi_sensor_hid_feature(int kind,const uint8_t *report,uint32_t length);
extern "C" const char *fuxi_sensor_product(int kind);
extern "C" void fuxi_sensor_hid_set_sink(int kind,void (*sink)(void *,const uint8_t *,uint32_t),void *context);
extern "C" IOReturn fuxi_spu_client_open(IOService *,task_t,void *,UInt32,OSDictionary *,IOUserClient **);
class NativeHidInput : public IOHIDDevice {"""),
    ('    void setTouchOnly() {touchOnly=true;}', """    int sensorKind=-1;
    static IOReturn sensorAction(OSObject *owner,void *a0,void *a1,void *,void *) {
        NativeHidInput *self=OSDynamicCast(NativeHidInput,owner);
        IOBufferMemoryDescriptor *m=self?IOBufferMemoryDescriptor::withBytes(a0,(vm_size_t)(uintptr_t)a1,kIODirectionNone):nullptr;
        if(m){self->submitReport(m);m->release();}
        return kIOReturnSuccess;
    }
    static void sensorNotify(void *context,const uint8_t *report,uint32_t length) {
        NativeHidInput *self=static_cast<NativeHidInput *>(context);
        if(self && self->inputLoop)self->inputLoop->runAction(&NativeHidInput::sensorAction,self,(void *)(uintptr_t)report,(void *)(uintptr_t)length);
    }
    void setSensor(int kind) {sensorKind=kind;}
    IOReturn setReport(IOMemoryDescriptor *report,unsigned type,IOOptionBits options) override {
        if(sensorKind<0)return IOHIDDevice::setReport(report,type,options);
        uint8_t r[16]={};const IOByteCount n=report?report->getLength():0;
        if(type!=2 || !n || n>sizeof r)return kIOReturnUnsupported;   // 2: kIOHIDReportTypeFeature
        if(report->prepare()!=kIOReturnSuccess)return kIOReturnVMError;
        report->readBytes(0,r,n);report->complete();fuxi_sensor_hid_feature(sensorKind,r,(uint32_t)n);return kIOReturnSuccess;
    }
    IOReturn newUserClient(task_t task,void *security,UInt32 type,OSDictionary *properties,IOUserClient **handler) override {
        if(sensorKind==6 && type==0x61736864)return fuxi_spu_client_open(this,task,security,type,properties,handler);
        return IOHIDDevice::newUserClient(task,security,type,properties,handler);
    }
    void setTouchOnly() {touchOnly=true;}"""),
    ('return OSString::withCString(touchOnly?"SPI":"Virtual");', 'return OSString::withCString(sensorKind>=0?"ADSP":touchOnly?"SPI":"Virtual");'),
    ('return OSString::withCString(touchOnly?"Offline touch digitizer":"Offline HID input probe");', 'return OSString::withCString(sensorKind>=0?fuxi_sensor_product(sensorKind):touchOnly?"Offline touch digitizer":"Offline HID input probe");'),
    ('        if(!out)return kIOReturnBadArgument;\n', """        if(!out)return kIOReturnBadArgument;
        if(sensorKind>=0) {
            size_t n=0;const uint8_t *d=fuxi_sensor_descriptor(sensorKind,&n);
            *out=d?IOBufferMemoryDescriptor::withBytes(d,n,kIODirectionNone):nullptr;
            return *out?kIOReturnSuccess:kIOReturnNoMemory;
        }
"""),
    ('inputLoop=IOWorkLoop::workLoop();if(!inputLoop)return false;\n', """inputLoop=IOWorkLoop::workLoop();if(!inputLoop)return false;
        if(sensorKind>=0) {
            setProperty("Built-In",true);
            if(sensorKind==4)setProperty("Placement",1u,32);
            if(sensorKind==6) {
                OSDictionary *types=OSDictionary::withCapacity(1);OSString *path=OSString::withCString("AppleSPU.kext/PlugIns/AppleSPULib.plugin");
                if(types && path && types->setObject("7ACF5332-1A35-4893-87CB-BA64E1887FAE",path))setProperty("IOCFPlugInTypes",types);
                OSSafeReleaseNULL(types);OSSafeReleaseNULL(path);
                setProperty("NativeSandboxGrantProcess","backboardd,locationd");
            }
            if(!IOHIDDevice::start(provider))return false;
            fuxi_sensor_hid_set_sink(sensorKind,&NativeHidInput::sensorNotify,this);
            return true;
        }
"""),
    ('    void stop(IOService *provider) override {\n', """    void stop(IOService *provider) override {
        if(sensorKind>=0){fuxi_sensor_hid_set_sink(sensorKind,nullptr,nullptr);IOHIDDevice::stop(provider);return;}
"""),
):
    require(shared.count(old) == 1, 'sensor patch anchor ' + old[:60])
    shared = shared.replace(old, new)
# digitizer-only (fuxi-touch-digitizer-only=1) is decided at the top of start(): it must not catch a sensor device
old = '&& digitizerOnly==1)touchOnly=true; '
require(shared.count(old) == 1, 'digitizer-only anchor')
shared = shared.replace(old, '&& digitizerOnly==1 && sensorKind<0)touchOnly=true; ')
shared += '\nextern "C" IOService *native_hid_sensor_allocate(int kind) {NativeHidInput *device=new NativeHidInput;if(device)device->setSensor(kind);return device;}\n'
SRC.write_text('// ios17 copy''')])
edit(S / 'build-ios17-legacy-display.py', [
 ("            # the battery (power.md section 4)", "            ROOT / 'kits/sheng/FuxiSensorsRpc.cpp', ROOT / 'kits/sheng/FuxiSpuClient.cpp',   # fuxi amp12: the ADSP sensors\n            # the battery (power.md section 4)"),
 ("'FuxiModemFirmware', 'FuxiRpmhCorner', 'FuxiModemStubs', 'coachz_baseband'}", "'FuxiModemFirmware', 'FuxiRpmhCorner', 'FuxiModemStubs', 'coachz_baseband',\n                      'FuxiSensorsRpc', 'FuxiSpuClient', 'fuxi_sensors', 'FuxiSensorsHidLog', 'SensorsCompassStub', 'SensorsSsc', 'SensorsPb', 'SensorsCore',\n                      'SensorsFixed', 'SensorsOrient', 'SensorsHid', 'SensorsRpc', 'SensorsPack'}"),
 ("    if src.stem == 'ShengBattery':\n", "    if src.stem == 'FuxiSpuClient':   # its metaclass registers late (HidInputProbe.cpp)\n        late_obj = OUT / 'FuxiSpuClient.late.o'\n        run(['llvm-objcopy', '--remove-section=__DATA,__mod_init_func', '--globalize-symbol=__GLOBAL__sub_I_FuxiSpuClient.cpp', obj, late_obj])\n        obj = late_obj\n    if src.stem == 'ShengBattery':\n"),
 ("'FuxiModemFirmware.c', 'FuxiRpmhCorner.c', 'FuxiModemStubs.c'):", "'FuxiModemFirmware.c', 'FuxiRpmhCorner.c', 'FuxiModemStubs.c',\n            'fuxi_sensors.c', 'FuxiSensorsHidLog.c', 'SensorsCompassStub.c', 'SensorsSsc.c', 'SensorsPb.c', 'SensorsCore.c', 'SensorsFixed.c',\n            'SensorsOrient.c', 'SensorsHid.c', 'SensorsRpc.c', 'SensorsPack.c'):"),
 ("if src.name in ('fuxi_modem.c', 'fuxi_ipa.c', 'FuxiModemFirmware.c') else", "if src.name in ('fuxi_modem.c', 'fuxi_ipa.c', 'FuxiModemFirmware.c', 'fuxi_sensors.c') else"),
 ("    subprocess.run(scmd + ['-mgeneral-regs-only'] + extra + ['-I', str(ROOT / 'kits/sheng')],", "    if src.stem == 'fuxi_sensors' or src.stem == 'FuxiSensorsHidLog' or src.stem.startswith('Sensors'): scmd.append('-Oz')\n    subprocess.run(scmd + ['-mgeneral-regs-only'] + extra + ['-I', str(ROOT / 'kits/sheng')],")])
for f, s in out.items():
    if '--apply' in sys.argv: f.write_text(s)
    print('已改' if '--apply' in sys.argv else '可套用', f.name)
