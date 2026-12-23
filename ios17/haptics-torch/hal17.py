# 给 iOS 17 的 ShengAudioPlugIn.c 加 Actuator 设备(8)和它的输出流(9)。喇叭/麦克风的分支一行不改；内核 haptics=0 时发震动命令只会返回“未就绪”。
import sys
s = open(sys.argv[1]).read()
def r(a, b, n=1):
    global s; assert s.count(a) == n, (a[:80], s.count(a)); s = s.replace(a, b)
r('kLastObject = kVolume4};', 'kActDevice = 8, kActStream = 9, kLastObject = kActStream};\n// fuxi 2026-12-23: the "Actuator" device (from the iOS 27 plug-in): mono haptic stream -> ShengAudioSetHaptic -> PM8550B vibrator.\n#define kActuatorUID "Actuator"')
r('static UInt32 gIoUsers;\n', 'static UInt32 gIoUsers;\nstatic UInt32 gActUsers, gActSilentFrames;\nstatic bool gActStreaming;\nstatic uint64_t gActAnchorHost, gActSeed;\n')
r('// ---- Kernel service ---', 'static void sendHaptic(uint32_t amp, uint32_t ms) {\n    const uint64_t args[2] = {amp, ms};\n    if (gConnect) IOConnectCallScalarMethod(gConnect, ShengAudioSetHaptic, args, 2, NULL, NULL);\n}\n// ---- Kernel service ---')
r('    if (o == kPlugIn) list[n++] = kDevice;\n', '    if (o == kPlugIn) {list[n++] = kDevice; list[n++] = kActDevice;}\n    else if (o == kActDevice) {if (scope != kAudioObjectPropertyScopeInput) list[n++] = kActStream;}\n')
r("(o == kOutStream || o == kInStream)))) {", "(o == kOutStream || o == kInStream || o == kActStream)))) {")
r('            ((AudioObjectID *)outData)[0] = kDevice; *outDataSize = sizeof(AudioObjectID); return 0;\n', '            const UInt32 n = inDataSize >= 2 * sizeof(AudioObjectID) ? 2 : 1;\n            ((AudioObjectID *)outData)[0] = kDevice; if (n > 1) ((AudioObjectID *)outData)[1] = kActDevice;\n            *outDataSize = n * (UInt32)sizeof(AudioObjectID); return 0;\n')
r('            REPLY(AudioObjectID, uid && CFStringCompare', '            if (uid && CFStringCompare(uid, CFSTR(kActuatorUID), 0) == kCFCompareEqualTo) REPLY(AudioObjectID, kActDevice);\n            REPLY(AudioObjectID, uid && CFStringCompare')
dev = '''    case kActDevice:
        switch (s) {
        case kAudioObjectPropertyBaseClass: REPLY(AudioClassID, kAudioObjectClassID);
        case kAudioObjectPropertyClass: REPLY(AudioClassID, kAudioDeviceClassID);
        case kAudioObjectPropertyOwner: REPLY(AudioObjectID, kPlugIn);
        case kAudioObjectPropertyManufacturer: REPLY_STR("UniXNU");
        case kAudioObjectPropertyName:
        case kAudioDevicePropertyDeviceUID:
        case kAudioDevicePropertyModelUID:
        case kAudioObjectPropertyModelName: REPLY_STR(kActuatorUID);
        case kAudioObjectPropertySerialNumber: REPLY_STR("0003");
        case kAudioObjectPropertyFirmwareVersion: REPLY_STR("1.0");
        case kAudioObjectPropertyIdentify:
        case 'accs':
        case 'auto':
        case kAudioDevicePropertyClockDomain:
        case kAudioDevicePropertyDeviceCanBeDefaultDevice:
        case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice:
        case kAudioDevicePropertyLatency:
        case kAudioDevicePropertyIsHidden: REPLY(UInt32, 0);
        case kAudioObjectPropertyElementName: REPLY_STR("");
        case kAudioDevicePropertyConfigurationApplication: REPLY_STR("com.apple.Preferences");
        case kAudioDevicePropertyTransportType: REPLY(UInt32, kAudioDeviceTransportTypeBuiltIn);
        case kAudioDevicePropertyRelatedDevices: REPLY(AudioObjectID, kActDevice);
        case kAudioDevicePropertyDeviceIsAlive:
        case kAudioDevicePropertyClockIsStable: REPLY(UInt32, 1);
        case kAudioDevicePropertyDeviceIsRunning: REPLY(UInt32, gActUsers > 0);
        case kAudioDevicePropertySafetyOffset: REPLY(UInt32, SHENG_AUDIO_PERIOD_FRAMES);
        case kAudioDevicePropertyNominalSampleRate: REPLY(Float64, kRate);
        case kAudioDevicePropertyAvailableNominalSampleRates: REPLY(AudioValueRange, ((AudioValueRange){kRate, kRate}));
        case kAudioDevicePropertyZeroTimeStampPeriod: REPLY(UInt32, kZeroPeriod);
        case kAudioDevicePropertyClockAlgorithm: REPLY(UInt32, kAudioDeviceClockAlgorithmRaw);
        case 'fsz#': REPLY(AudioValueRange, ((AudioValueRange){64.0, 1024.0}));
        case kAudioDevicePropertyPreferredChannelsForStereo: {
            if (inDataSize < 2 * sizeof(UInt32)) return kAudioHardwareBadPropertySizeError;
            ((UInt32 *)outData)[0] = 1; ((UInt32 *)outData)[1] = 1; *outDataSize = 2 * sizeof(UInt32); return 0;
        }
        case kAudioDevicePropertyPreferredChannelLayout: {
            const UInt32 bytes = (UInt32)(offsetof(AudioChannelLayout, mChannelDescriptions) + sizeof(AudioChannelDescription));
            if (inDataSize < bytes) return kAudioHardwareBadPropertySizeError;
            AudioChannelLayout *l = outData;
            memset(l, 0, bytes);
            l->mChannelLayoutTag = kAudioChannelLayoutTag_UseChannelDescriptions;
            l->mNumberChannelDescriptions = 1;
            l->mChannelDescriptions[0].mChannelLabel = kAudioChannelLabel_Mono;
            *outDataSize = bytes; return 0;
        }
        case kAudioObjectPropertyControlList: *outDataSize = 0; return 0;
        case kAudioObjectPropertyOwnedObjects:
        case kAudioDevicePropertyStreams:
            if (a->mScope == kAudioObjectPropertyScopeInput || inDataSize < sizeof(AudioObjectID)) {*outDataSize = 0; return 0;}
            REPLY(AudioObjectID, kActStream);
        default: return kAudioHardwareUnknownPropertyError;
        }
    case kActStream:
        switch (s) {
        case kAudioObjectPropertyBaseClass: REPLY(AudioClassID, kAudioObjectClassID);
        case kAudioObjectPropertyClass: REPLY(AudioClassID, kAudioStreamClassID);
        case kAudioObjectPropertyOwner: REPLY(AudioObjectID, kActDevice);
        case kAudioObjectPropertyName: REPLY_STR(kActuatorUID);
        case kAudioObjectPropertyOwnedObjects: *outDataSize = 0; return 0;
        case kAudioStreamPropertyIsActive:
        case kAudioStreamPropertyStartingChannel: REPLY(UInt32, 1);
        case kAudioStreamPropertyDirection:
        case kAudioStreamPropertyLatency: REPLY(UInt32, 0);
        case kAudioStreamPropertyTerminalType: REPLY(UInt32, kAudioStreamTerminalTypeUnknown);
        case kAudioStreamPropertyVirtualFormat:
        case kAudioStreamPropertyPhysicalFormat: REPLY(AudioStreamBasicDescription, format(1));
        case kAudioStreamPropertyAvailableVirtualFormats:
        case kAudioStreamPropertyAvailablePhysicalFormats: {
            AudioStreamRangedDescription d1 = {format(1), {kRate, kRate}};
            REPLY(AudioStreamRangedDescription, d1);
        }
        default: return kAudioHardwareUnknownPropertyError;
        }
'''
r('    case kOutStream:\n    case kInStream: {\n        const UInt32 channels', dev + '    case kOutStream:\n    case kInStream: {\n        const UInt32 channels')
r('    if (o != kDevice) return kAudioHardwareBadObjectError;\n    pthread_mutex_lock(&gLock);\n    OSStatus r = 0;\n', '''    if (o == kActDevice) {
        pthread_mutex_lock(&gLock);
        const bool ready = gActUsers || !connectService();
        if (ready && gActUsers++ == 0) {
            setHostClock();
            gActAnchorHost = mach_absolute_time(); gActSeed++; gActStreaming = false; gActSilentFrames = 0;
            fuxiHalBeacon("actuator");
        }
        pthread_mutex_unlock(&gLock);
        return ready ? 0 : kAudioHardwareNotRunningError;
    }
    if (o != kDevice) return kAudioHardwareBadObjectError;
    pthread_mutex_lock(&gLock);
    OSStatus r = 0;
''')
r('// ---- IO ---', 'static void fuxiHalBeacon(const char *what);\n// ---- IO ---')
r('    if (o != kDevice) return kAudioHardwareBadObjectError;\n    pthread_mutex_lock(&gLock);\n    if (gIoUsers &&', '    if (o == kActDevice) {\n        pthread_mutex_lock(&gLock);\n        if (gActUsers && --gActUsers == 0) {gActStreaming = false; gActSilentFrames = 0; sendHaptic(0, 0);}\n        pthread_mutex_unlock(&gLock);\n        return 0;\n    }\n    if (o != kDevice) return kAudioHardwareBadObjectError;\n    pthread_mutex_lock(&gLock);\n    if (gIoUsers &&')
r('    (void)d; (void)o; (void)client;\n    if (!gControl) return kAudioHardwareNotRunningError;\n    uint32_t seq;\n', '''    (void)d; (void)client;
    if (o == kActDevice) {
        const uint64_t now = mach_absolute_time(), from = gActAnchorHost ? gActAnchorHost : now;
        const Float64 span = gHostTicksPerFrame * kZeroPeriod;
        const uint64_t turns = (uint64_t)((Float64)(now - from) / span);
        *sampleTime = (Float64)(turns * kZeroPeriod); *hostTime = from + (uint64_t)((Float64)turns * span); *seed = 1 + gActSeed;
        return 0;
    }
    if (!gControl) return kAudioHardwareNotRunningError;
    uint32_t seq;
''')
r('    (void)d; (void)o; (void)client; (void)secondary;\n    if (!gControl) return 0;\n', '''    (void)d; (void)o; (void)client; (void)secondary;
    if (stream == kActStream) {   // the iOS 27 plug-in's mapping: peak -> 36..127, stop after 4 ms of silence
        if (op != kAudioServerPlugInIOOperationWriteMix) return 0;
        const Float32 *in = main;
        Float32 top = 0;
        for (UInt32 i = 0; i < frames; ++i) {const Float32 v = fabsf(in[i]); if (v > top) top = v;}
        if (top > 0.015f) {
            gActSilentFrames = 0; gActStreaming = true;
            UInt32 amp = 36u + (UInt32)(sqrtf(fminf(top, 1.0f)) * 91.0f + 0.5f), ms = (UInt32)(((uint64_t)frames * 1000 + SHENG_AUDIO_RATE - 1) / SHENG_AUDIO_RATE) + 4u;
            sendHaptic(amp > 127u ? 127u : amp, ms < 8u ? 8u : ms);
        } else if (gActStreaming && (gActSilentFrames += frames) >= 192u) {gActStreaming = false; gActSilentFrames = 0; sendHaptic(0, 0);}
        return 0;
    }
    if (!gControl) return 0;
''')
open(sys.argv[2], 'w', newline='\n').write(s); print('ok', len(s))
