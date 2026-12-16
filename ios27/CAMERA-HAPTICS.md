# 相机与震动（iOS 27 / 24A446）

本文记录截至 2026-12-16 回退 iOS 17 前，小米 13（`fuxi` / SM8550）在 iOS 27（24A446）上的**震动（PM8550B 线性马达）**与**相机（Stage 1–3）**代码、实测进展与余留问题。

---

## 一、震动（PM8550B `HAP525_HV`）

### 1. 代码改动与提交
- `26a9089`：将自研早期震动实现（`1200 mV` 驱动，实测铃声无震感）替换为 `Mrioosts` 的 `PM8550B HAP525_HV` 驱动（`package/FuxiHaptics.cpp`、`package/FuxiHapticsCore.h`），接口保持 `fuxi_haptics_set` / `fuxi_haptics_probe` 不变：
  - 采用硬件 `AUTO_BRAKE` 闭环刹车、`15 ms` 最短时窗；
  - 严格限定在出厂安全幅值：**持续流（stream）上限 `2400 mV`（`vmax=0x30`），点按（tap）上限 `3600 mV`**；
  - 默认 `haptics=1` 开启。
- `6226e46`：由于开机早期串口缓冲区突发易丢行，新增在首次 stream 调用时补打 `PM8550B HAP525_HV ready`、`boot test`、`coil audit` 与 `live-diag` 诊断摘要。
- `e51e9c2`（已审查待合并，未进入 `nm22`）：在 `package/FuxiHaptics.cpp` 与 `package/GpuPowerProbe.cpp`（`fuxiStatThread`）增加每 10 s 周期计数打印（`[fuxi-haptics] stats state= set= stop= ok= err= fault= rc=`），纯计数观测、不改变震动行为与电压/刹车逻辑。

### 2. 实测验证（`6226e46-nm21` `nm21a` 与 `6226e46-nm22` `merge2a/b`）
- 初始化就绪：`PM8550B HAP525_HV ready apid=(631,632,556) rev=(4.0,ptn=4,hbst=0x2) hv=1 clamp5v=0 fault=0`。
- 实时流验证：`live-diag rc=0 hpwr=0x1 en=0x80 play=0x89 vmax=0x30 (2400 mV) amp=0x31 fault=0 hbst=(fol=0xe0 en=0 st4=0)`，累计 `16` 次 live stream 调用均 `rc=0`、零故障；`hbst fol=0xe0` 确认硬件 follow 已启用。
- 未完成项：早期 7 轮测试中有 2 轮日志未出现 stream 行，需 `e51e9c2` 合入后区分是“串口丢行”还是“未下发请求”；同时用户实机手感干脆度（启动速度/刹车干脆度）尚未单独调参（`fuxi-hap-vmax-mv` / `fuxi-hap-brake` 保留）。

---

## 二、相机（Stage 1–3）

### 1. 代码改动与提交
- `c70f6c5`（opt-in，默认 **`camera=0 fuxicamera=0`** 关闭，零影响日常）：
  - **Stage 1（用户态 HAL 与 IOKit 服务）**：新增 `AppleCamera` IOKit 服务（`package/FuxiCameraService.cpp`、`package/FuxiCameraProbe.cpp`）、`patches/xnu/fuxi-camera-hal-mount.patch`（挂载 `ISP.mediacapture` 与 16 份经 `scripts/sanitize-camera-v57.py` 清洗的 V57 配置 plist）、`scripts/append-camera-addon.py` 与 `scripts/build-camera-hal.py`。
  - **Stage 2（内核硬件驱动 `/dev/fuxi-camera`）**：移植 MIT 协议的 SM8550 驱动 `package/fuxi_camera.c` / `package/fuxi_camera_proto.h`，配合 `patches/xnu/fuxi-camera-dev-sandbox.patch`（`security/mac_vfs.c` 对 `/dev/fuxi-camera` 放行），强符号导出 `fuxi_camera_hw_probe`（`package/FuxiCameraHwProbe.c`）防止静态库裁剪。
  - **Stage 3（帧转换库）**：新增 `camera/FuxiLiveCamera.h`（RAW10 解包与 NV12/NV12-10bit/BGRA 去马赛克）。
- `ea2b2d3`：`scripts/build-fuxi-gpu-addon.py` 增加可选 `FUXI_CAMERA_HAL=1` 打包支持。
- `54d5a68`（互审修正）：`fuxi_camera.c` 的 RPMh `vote()` 改与 `sm8550_apps_smmu_lock()` 共用全局锁并使用 **TCS 2**（避免与 ADSP 的 TCS 1 冲突及 RMW `irq_enable`）。
- `163b7d2`：`vote()` 改为等待 TCS 2 完成位且超时返回失败。
- `6226e46`：在开机 35 s 后通过串口重印 `FUXI CAMERA: late-summary` 摘要。

### 2. 硬件与上机验证现状
1. **硬件上电与 I2C（`nm21a`，`fuxicamera=2`）**：
   - 前摄 OV32C 三路供电（`ldom3` 2800 mV、`ldom5` 1800 mV、`ldom1` 1104 mV）、Titan GDSC（46 µs）、MCLK4（19.2 MHz）、CCI I2C（0 错误 / 0 卡死）及逆序下电全部 **`rc=0`**；
   - I2C 探测应答 `0x18` 与 `0x51`（读出 EEPROM 16B 非零校准数据）。对照同代源码确认 **`0x18` 为 OV32C Always-On（AON）待机核**，需先通过 `0x18` 写入 `0x1000=0x00, 0x1001=0x04` 唤醒主成像核 `0x10`。
2. **用户态 App 与实机黑屏确认（`cam1log` + `6226e46-nm22` `showMerge`）**：
   - `cam1log`（`568f193`）中挂载阶段均 `status 0`，`Camera` 进程正常拉起（`didCreateScene` / `Create Active completed` / `running-suspended`，0 崩溃），但存在 `FigCaptureSessionCreate failed (err=-16151)`（`FigXPC signalled err=-16151`）。
   - **用户在 `showMerge`（`6226e46-nm22`）上实机确认：桌面相机软件可以正常打开且不闪退，但预览黑屏无画面**。

### 3. 余留卡点与下一步方向（尚未实施）
1. **解决 `-16151` 与拉起 `cameracaptured`**：`cam1log` 中 `cameracaptured` 进程出现次数为 `0`（从未启动）。需核查 `lite=1` 是否拦截了 `com.apple.cameracaptured`，并在 `build-fuxi-gpu-addon.py` 中参照上游为 `xpc/launchd.plist` 补充 `CI_ENABLE_METAL_GPU=0` 与 `CI_SKIP_PREWARMING_SDOF_RENDERING=1`。
2. **打通真实传感器出图**：在 `fuxi_camera.c` 中加入 OV32C AON `0x18` 唤醒两笔寄存器写入以探测主核 `0x10`，并按硬件档位（`fuxicamera=7/8`）补齐设备树传感器初始化序列（`fuxi,camera-tab-*`），再接通 `FuxiIspCapture` → `FuxiLiveCamera` 数据流。
