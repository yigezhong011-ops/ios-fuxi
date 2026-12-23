# amp10：搬 iOS 27 上验证过的 PM8550B 震动驱动（FuxiHaptics.cpp / FuxiHapticsCore.h 原样拷贝，只把默认值改成 0=关）。
# haptics=0/不写：不碰硬件；1：驱动就绪，等系统调用；2：开机约 18 秒后自检震一下。
import pathlib, sys
h = pathlib.Path.home(); w = h / 'i17/ws'; src = h / 'nm/wt/package'; go = '--apply' in sys.argv
def edit(p, pairs):
    f = w / p; s = f.read_text()
    for a, b in pairs:
        assert s.count(a) == 1, (p, a[:70], s.count(a)); s = s.replace(a, b)
    if go: f.write_text(s)
    print('已改' if go else '可以改', p)
s = (src / 'FuxiHaptics.cpp').read_text(); a = '    int mode = 1;\n    PE_parse_boot_argn("haptics", &mode, sizeof(mode));'; assert s.count(a) == 1
s = s.replace(a, a.replace('mode = 1;', 'mode = 0;   /* iOS 17: off unless asked for */'))
for n, t in (('FuxiHaptics.cpp', s), ('FuxiHapticsCore.h', (src / 'FuxiHapticsCore.h').read_text())):
    f = w / 'device/package' / n; assert not f.exists() or f.read_text() == t, n
    if go: f.write_text(t)
edit('device/package/ShengAudioAbi.h', [('enum {ShengAudioSetHostClock = 4};', '/* Selector 5 (fuxi): the PM8550B vibrator, (amp 0..255, duration_ms). */\nenum {ShengAudioSetHostClock = 4, ShengAudioSetHaptic = 5};')])
edit('device/package/ShengAudioService.cpp', [
 ('extern "C" {volatile int32_t native_audio_service[8];}', 'extern "C" {volatile int32_t native_audio_service[10];}\nextern "C" int fuxi_haptics_set(uint32_t amp, uint32_t duration_ms);   // 0 accepted'),
 ('            return setHostClock(owner, args->scalarInput[0]);\n', '            return setHostClock(owner, args->scalarInput[0]);\n'
  '        if (selector == ShengAudioSetHaptic && args->scalarInputCount == 2 && !args->structureInputSize)\n'
  '            return fuxi_haptics_set((uint32_t)args->scalarInput[0], (uint32_t)args->scalarInput[1]) ? kIOReturnNotReady : kIOReturnSuccess;\n'),
 ('// Called by AudioProbe.cpp once the speaker path is ready', '// The audio server\'s haptic server waits for a service of this class before it starts.\n'
  'class AHSFirmwareReadyNotifier : public IOService {\n    OSDeclareDefaultStructors(AHSFirmwareReadyNotifier)\npublic:\n'
  '    bool startNotifier() {registerService(); return true;}\n};\nOSDefineMetaClassAndStructors(AHSFirmwareReadyNotifier, IOService)\n\n'
  '// Called by AudioProbe.cpp once the speaker path is ready'),
 ('    audio->release();   // the platform\'s attachment keeps it\n}', '    audio->release();   // the platform\'s attachment keeps it\n'
  '    int haptics = 0;\n    PE_parse_boot_argn("haptics", &haptics, sizeof haptics);\n    if (haptics <= 0) return;\n'
  '    AHSFirmwareReadyNotifier *ahs = OSTypeAlloc(AHSFirmwareReadyNotifier);\n'
  '    if (!ahs || !ahs->init() || !ahs->attach(IOService::getPlatform())) {\n        if (ahs) ahs->release();\n        native_audio_service[6] = -1;\n        return;\n    }\n'
  '    if (!ahs->start(IOService::getPlatform()) || !ahs->startNotifier()) {\n        native_audio_service[6] = -2;\n        ahs->detach(IOService::getPlatform());\n        ahs->release();\n        return;\n    }\n'
  '    native_audio_service[6] = 1;\n    ahs->release();\n    IOLog("[fuxi-haptics] AHSFirmwareReadyNotifier published\\n");\n}')])
edit('device-ios17/scripts/data/Ios17LegacyDisplayProbe.cpp', [
 ('extern "C" void sheng_audio_probe(void); ', 'extern "C" void fuxi_haptics_probe(void);     // haptics=N (default 0): the PM8550B vibrator (FuxiHaptics.cpp)\nextern "C" void sheng_audio_probe(void); '),
 ('\tsheng_audio_probe();\n', '\tsheng_audio_probe();\n\tfuxi_haptics_probe();\n')])
edit('device-ios17/scripts/build-ios17-legacy-display.py', [
 ("ROOT / 'kits/sheng/AudioProbe.cpp', ROOT / 'kits/sheng/ShengAudioService.cpp',", "ROOT / 'kits/sheng/AudioProbe.cpp', ROOT / 'kits/sheng/ShengAudioService.cpp', ROOT / 'kits/sheng/FuxiHaptics.cpp',")])
