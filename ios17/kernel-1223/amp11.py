#!/usr/bin/env python3
"""amp11-torch.py WS [--apply]：手电筒（PM8550 FLASH_LED，0xee00）。寄存器顺序取自 Kerfand UniXNU-fuxi main f7cdb4b FuxiHaptics.cpp 的
fuxi_torch_set；按钮接法对照 Mrioosts 5847581。默认关（torch=1 才启用），不依赖震动初始化成功。"""
import sys, pathlib
ws = pathlib.Path(sys.argv[1]); P = ws / 'device/package'; out = {}
def edit(name, reps):
    s = (P / name).read_text()
    for a, b in reps:
        assert s.count(a) == 1, (name, a[:70], s.count(a)); s = s.replace(a, b)
    out[P / name] = s
edit('ShengAudioAbi.h', [('ShengAudioSetHaptic = 5};', 'ShengAudioSetHaptic = 5, ShengAudioSetTorch = 9};   // torch: level 0..1000, control-only clients (type 1)')])
edit('ShengAudioService.cpp', [
 ('"audiomxd,mediaserverd");', '"audiomxd,mediaserverd,SpringBoard");   // SpringBoard: the torch button, a type 1 client'),
 ('    task_t owner = nullptr;\n', '    task_t owner = nullptr;\n    UInt32 clientType = 0;\n'),
 ('        owner = task;\n', '        owner = task;\n        clientType = type;\n'),
 ('        sheng_audio_request(ShengAudioStopOutput);\n        sheng_audio_request(ShengAudioStopInput);\n', '        // A control-only client (type 1, the torch button) leaves the sound alone.\n        if (clientType == 0) {\n            sheng_audio_request(ShengAudioStopOutput);\n            sheng_audio_request(ShengAudioStopInput);\n        }\n'),
 ('        if (selector == ShengAudioSetHaptic &&', '        if (selector == ShengAudioSetTorch && args->scalarInputCount == 1 && !args->structureInputSize)\n            return fuxi_torch_set(args->scalarInput[0] > 1000 ? 1000u : (uint32_t)args->scalarInput[0]) ? kIOReturnNotReady : kIOReturnSuccess;\n        if (clientType != 0) return kIOReturnUnsupported;\n        if (selector == ShengAudioSetHaptic &&'),
 ('class ShengAudio : public IOService {', 'extern "C" int fuxi_torch_set(uint32_t level_milli);   // FuxiHaptics.cpp\nclass ShengAudio : public IOService {'),
])
edit('FuxiHaptics.cpp', [
 ('int gMode = 1;\n', '''int gMode = 1;
int gTorchMode = 0;
int gTorchApid = -1;
IOLock *gTorchLock;
volatile int gTorchReady = 0;

// PM8550 (SID 1) FLASH_LED, 4 channels; the two rear LEDs are channels 0 and 1.
void torchInit() {
    if (gTorchMode <= 0) return;
    int owner = -1;
    extern int findPpid(uint32_t, int *);
    gTorchApid = findPpid(0x1eeu, &owner);
    uint8_t type = 0, sub = 0;
    if (gTorchApid >= 0 && owner == gArb.ee) {
        (void)br_read8(gObs.va, &gArb, gTorchApid, 0x04, &type);
        (void)br_read8(gObs.va, &gArb, gTorchApid, 0x05, &sub);
        gTorchReady = type == 0x18u && sub == 0x07u;
    }
    printf("[fuxi-torch] apid=%d owner=%d type=%#x subtype=%#x ready=%d\\n", gTorchApid, owner, type, sub, gTorchReady);
}
'''),
 ('    native_haptics_stats[0] = 1;\n\n    gApid[FUXI_HAP_BLK_CFG]', '    native_haptics_stats[0] = 1;\n    torchInit();\n    if (gMode <= 0) return;\n\n    gApid[FUXI_HAP_BLK_CFG]'),
 ('    if (mode <= 0) {\n', '    PE_parse_boot_argn("torch", &gTorchMode, sizeof(gTorchMode));\n    if (mode <= 0 && gTorchMode <= 0) {\n'),
 ('    gLock = IOLockAlloc();\n    if (!gLock)', '    gLock = IOLockAlloc();\n    gTorchLock = IOLockAlloc();\n    if (!gLock || !gTorchLock)'),
 ('extern "C" int fuxi_haptics_tap(', '''// 0..1000; 25..200 mA for each of the two LEDs, the continuous range Kerfand's driver uses.
extern "C" int fuxi_torch_set(uint32_t level) {
    if (!gTorchReady || !gTorchLock) return -19;
    if (level > 1000u) level = 1000u;
    IOLockLock(gTorchLock);
    const uint32_t ma = level ? 25u + (level * 175u) / 1000u : 0u;
    int rc = br_write8(gChn.va, gTorchApid, 0x4e, 0x00);
    if (!level) {
        const int off = br_write8(gChn.va, gTorchApid, 0x46, 0x00);
        if (!rc) rc = off;
    } else {
        if (!rc) rc = br_write8(gChn.va, gTorchApid, 0x46, 0x80);
        if (!rc) rc = br_write8(gChn.va, gTorchApid, 0x49, 0x0f);   // 5 mA a step
        for (uint8_t ch = 0; ch < 2 && !rc; ++ch) {
            rc = br_write8(gChn.va, gTorchApid, (uint8_t)(0x42 + ch), (uint8_t)(ma / 5u - 1u));
            if (!rc) rc = br_write8(gChn.va, gTorchApid, (uint8_t)(0x3e + ch), 0x00);
            if (!rc) rc = br_write8(gChn.va, gTorchApid, (uint8_t)(0x4a + ch), 0x01);
        }
        if (!rc) rc = br_write8(gChn.va, gTorchApid, 0x4e, 0x03);
        if (rc) {   // never leave it half on
            (void)br_write8(gChn.va, gTorchApid, 0x4e, 0x00);
            (void)br_write8(gChn.va, gTorchApid, 0x46, 0x00);
        }
    }
    IOLockUnlock(gTorchLock);
    printf("[fuxi-torch] level=%u ma=%u rc=%d\\n", level, ma, rc);
    return rc;
}

extern "C" int fuxi_haptics_tap('''),
])
# findPpid 定义在后面，同一个匿名空间：改成前置声明
s = out[P / 'FuxiHaptics.cpp']; s = s.replace('    extern int findPpid(uint32_t, int *);\n', ''); a = 'int gTorchMode = 0;\n'; assert s.count(a) == 1
out[P / 'FuxiHaptics.cpp'] = s.replace(a, 'int findPpid(uint32_t ppid, int *owner_out);\n' + a)
for f, s in out.items():
    if '--apply' in sys.argv: f.write_text(s)
    print('已改' if '--apply' in sys.argv else '可套用', f.name)
