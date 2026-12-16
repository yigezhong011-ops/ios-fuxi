# 系统 UI 震动（任务 1）调研结论与方案

日期：2026-12-08　作者：Claude　状态：**调研完成，代码未动**（等用户 / Antigravity 确认方向）

## 现状

- **内核侧已经通了**：
  - `package/FuxiHaptics.cpp` 驱动 PM8550B HV-Haptics（SID 7，T_LRA 5882 us，vmax 1200 mV）。
  - `ShengAudioService.cpp` 的选择子 `ShengAudioSetHaptic = 5` 收 `(amp, duration_ms)`，调用 `fuxi_haptics_set()`。
- **缺用户态通路**：iOS 的系统震动（键盘、开关、长按、CoreHaptics）走的是 audiomxd → VirtualAudio 的 **"Actuator" 设备**（iPhone 的线性马达在 iOS 里被当成一路音频输出）。我们的 HAL 插件现在只发布一个 UID 为 `"Codec"` 的设备，所以没有任何震动请求能进来。
- **上游没有现成实现**：
  - UniXNU-sheng 是平板，没有马达。
  - Mrioosts/UniXNU-fuxi `c742d52` 只加了内核驱动（`FuxiHapticsProbe.cpp` 和 `FuxiHapticsCore.h`），没有用户态通路。

## VirtualAudio 里的证据

来源是本地反汇编日志 `ios27\stage4b\symbolicate-va2.log`，只在本地，不外传。

- 设备工厂按 UID 选设备类，其中包括 `Actuator`；对应类是 `Device_Actuator_Aspen.cpp` 和 `ActuatorSettingsFactory_Aspen.cpp`。
- `0x37f598`：`"Invalid ActuatorDatabaseType in platform attributes"`（std::logic_error）。也就是说，Actuator 的设置取自**平台属性**，而平台属性由 `acoustic-id` / 产品身份决定。
- `0x99e84`：`"HapticAttenuationIODelegate created for Actuator VAD"`。`0x1032bc`：`"CPMS: Setting Actuator ThermalBudget"`。说明 Actuator 有独立的 DSP 链和功耗预算。
- Round 94+ 加 `acoustic-id = 8023` 和 `[adt.product.haptics.u32]`，正是为了让平台属性带上 Actuator。代价是 `RoutingSettings_N71.cpp:0x395e10` 的 `cinematicRecordingDSPList` 断言，扬声器无声。

## 方案（推荐 A）

**A. 沿用上游身份，扩展我们已有的断言绕过**
1. 恢复 `acoustic-id = 8023` 和 `[adt.product.haptics.u32]`。
2. 用现有的 `hookAVGestalt` 手法，再绕过 `cinematicRecordingDSPList` 这个断言。Stage 4D 已经这样绕过了 `webcamRecordingDSPList`，用的是同一套 RoutingSettings。
3. HAL 插件新增第二个设备 UID `"Actuator"`：
   - 单声道输出流。
   - IO 写入时按 10 ms 窗口算包络（峰值转成 0..1000 的幅度，持续时长取窗口长度），合并成一次 `ShengAudioSetHaptic(amp, ms)`。
   - 全程不碰扬声器的环形缓冲区。
4. 用启动参数 `fuxi-hap-hal=1` 开关，**默认关**。关闭时插件行为和现在逐字节一致，保证 `trace 128 / writes > 0` 不受影响。

**B. 不改身份，绕开 VirtualAudio**：在 SpringBoard / UIKit 层 hook `UIFeedbackGenerator`，直接调内核。改动面小，但只覆盖 UIKit 反馈，不覆盖 CoreHaptics 和系统声音震动；而且属于自己发明的路径，不符合“移植、不重写”。

## 风险与需要先确认的

- A 的第 1、2 步会动 `profile.toml` 和 VirtualAudio 路由，这正是上次导致无声的地方。必须先只做 1+2（不加 Actuator 设备），上机验证扬声器仍是 `trace 128 / writes > 0`，再做第 3 步。
- `cinematicRecordingDSPList` 是 `AVGestalt` 问题，还是 RoutingSettings 直接读 plist，需要先在反汇编里确认 `0x395e10` 附近的调用。如果不是 AVGestalt，就得换成 `text_fixups`。
- 每一步都要 CI 编译加实机实测，排队归 Antigravity。

## 实施记录（2026-12-08，分支 `claude/haptics-a`，基于 `d48afeb`）

上面"方案 A"里有两处已按反汇编修正：
- 第 2 条不是 `AVGestalt` 问题：`0x31c330` 缓存的是 `helper() && (acoustic-id >> 4) > 500`，8023 >> 4 = 501。所以改用 `text_fixups`，不用 hook。
- 幅度范围是内核的 0..127（`fuxi_haptics_set`），不是 0..1000。

**第 1 步：`2a65103`，补丁 `haptics-step1-adt-fixups.patch`**
- `profile.toml`：恢复 `[adt.product.audio.u32] acoustic-id = 8023`，以及 `[adt.product.haptics.u32]`（closed-loop / supports-3rd-party-haptics / power-control-features）。
- `board.toml`：恢复 Round 94+ 的 4 条 `VirtualAudio` `text_fixups`，再加第 5 条：
  - 位置 `VirtualAudio,31c354,60425639,00008052`。
  - 原指令 `ldrb w0,[x19,#0x590]` 改成 `mov w0,#0`，让"支持 cinematic 录音"恒为假。
  - 效果：`0x1a13f0` 调用 `0x395c54` 时 `w0 = 0`，在 `0x395c6c` 处 `tbz` 直接返回，不再抛 `cinematicRecordingDSPList`。
- 上机验收：扬声器仍是 `trace 128 / writes > 0`。

**第 2 步：`28b891b`，补丁 `haptics-step2-hal-actuator.patch`**
- 内核 `ShengAudioService`：读启动参数 `fuxi-hap-hal`，写成服务属性 `FuxiHapHal`。
- HAL：`Initialize` 读到 `FuxiHapHal != 0` 时，才发布对象 8（设备 `"Actuator"`）和对象 9（单声道输出流）。不加参数时，这两个对象回 `BadObject`，所有列表与之前逐字节一致。
- IO 路径：
  - `DoIOOperation` 对 Actuator 设备只取块峰值，换算成 amp（0..127）和 ms（块长 + 6，上限 250），交给工作线程。
  - 工作线程调用 `ShengAudioSetHaptic`。IO 线程不进内核，因为首次 SPMI 约 3 ms。
  - 低于 2% 满幅按静音处理，不下发。
  - Actuator 有自己的时间线（`StartIO` 起算），不碰扬声器环形缓冲，不调用 `ShengAudioStartOutput`。
- 上机验收：
  - 加 `fuxi-hap-hal=1`，日志应有 `ShengAudio: Actuator device published`。
  - 键盘、开关、长按菜单等系统 UI 应有震动。
  - 扬声器仍是 `trace 128 / writes > 0`。
- 未做本机编译：WSL 没有 macOS SDK。HAL 构建带 `-Werror`，以 CI 结果为准。
