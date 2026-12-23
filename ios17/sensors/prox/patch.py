#!/usr/bin/env python3
"""prox/patch.py：靠近熄屏（fuxisensors 位 16，默认关，叠在 als/ 之上）。backboardd 17.7 只认事件标志 0x40，原装解析只给 1，改由转交程序发。"""
import pathlib
D = pathlib.Path('/mnt/e/DSH-Fuxi/dump/sens17/prox')
def edit(name, reps):
    p = D / name; s = p.read_text()
    for a, b in reps:
        assert s.count(a) == 1, (name, a[:70], s.count(a)); s = s.replace(a, b)
    p.write_text(s, newline='\n')
edit('FuxiSpuClient.cpp', [
('extern "C" void fuxi_sensors_light(uint32_t out[2]);', 'extern "C" void fuxi_sensors_light(uint32_t out[2]);\nextern "C" uint32_t fuxi_sensors_near(void);   // bit 31: a proximity sample came, bit 0: near'),
('            fuxi_sensors_light(out + 2);\n', '''            fuxi_sensors_light(out + 2);
            static int prox = -1;   // fuxisensors bit 16: bits 30 (valid) and 31 (near) of the light level carry proximity
            if (prox < 0) {unsigned bits = 0; prox = PE_parse_boot_argn("fuxisensors", &bits, sizeof bits) && (bits & 16);}
            if (prox) {
                const uint32_t near = fuxi_sensors_near();
                out[2] = (out[2] & 0x3fffffffu) | (near >> 31) << 30 | (near & 1u) << 31;
            }
'''),
])
edit('fuxi-sensord17.m', [
('static bool gWanted[3];', 'static bool gWanted[4];'),
('enum {kLight, kMotion,', 'enum {kProx, kLight, kMotion,'),
('kPage[kServices] = {0xff00, 0xff0c, 0xff0c}, kUsage[kServices] = {4, 8, 4};', 'kPage[kServices] = {0xff00, 0xff00, 0xff0c, 0xff0c}, kUsage[kServices] = {8, 4, 8, 4};'),
('kName[kServices] = {"light", "motion", "motion9"};', 'kName[kServices] = {"prox", "light", "motion", "motion9"};'),
('static Ref (*lightEvent)(', '''// backboardd 17.7 takes "object present" from bit 0x40 of the detection mask; IOHIDEventDriver's report parser only gives 0 or 1.
static Ref (*proxEvent)(CFAllocatorRef, uint64_t ts, uint16_t mask, uint32_t options);
static bool gProx, gNear, gProxSeen;
static Ref (*lightEvent)('''),
('    if (k == kLight) return lightEvent(', '    if (k == kProx) return proxEvent(NULL, mach_absolute_time(), gNear ? 0x40 : 0, 0);\n    if (k == kLight) return lightEvent('),
('else updateDemand();\n    }\n', 'else if (k != kProx) updateDemand();\n    }\n'),
('type == (k == kLight ? 12u : 1u)', 'type == (k == kProx ? 14u : k == kLight ? 12u : 1u)'),
('    const uint64_t t = clock_gettime_nsec_np(CLOCK_MONOTONIC) / NSEC_PER_MSEC;\n    if (p.lightCount', '''    const uint64_t t = clock_gettime_nsec_np(CLOCK_MONOTONIC) / NSEC_PER_MSEC;
    if (gProx) {
        const bool valid = p.light >> 30 & 1, near = p.light >> 31;
        p.light &= 0x3fffffffu;
        if (valid && (near != gNear || !gProxSeen)) {
            static unsigned logged;
            gNear = near; gProxSeen = true;
            if (logged++ < 60) printf("[fuxi-sensord] prox %s\\n", near ? "near (0x40)" : "far");
            send(kProx);
        }
    }
    if (p.lightCount'''),
('        if (k == kLight) {\n            gProps[k][@"Orientation"]', '        if (k == kProx) gProps[k][@"Placement"] = @1;\n        if (k == kLight) {\n            gProps[k][@"Orientation"]'),
('    SYM(vendorEvent,', '    SYM(proxEvent, "IOHIDEventCreateProximtyEvent");   // the system\'s own spelling\n    SYM(vendorEvent,'),
('&& lightEvent && vendorEvent;', '&& lightEvent && vendorEvent && proxEvent;'),
('gWatch = bits & 0x200;', 'gWatch = bits & 0x200; gProx = gWanted[kProx] = (bits & 0x18) == 0x18;'),
('        if (gWanted[kLight] || gWanted[kMotion]) fx', '        if (gWanted[kProx]) printf("[fuxi-sensord] proximity goes through the daemon\\n");\n        if (gWanted[kProx] || gWanted[kLight] || gWanted[kMotion]) fx'),
])
