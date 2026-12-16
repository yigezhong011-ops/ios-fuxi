# iOS 17 → iOS 27 移植经过

**背景**：10 月到 12 月初，小米 13 跑的是 iOS 17。那段时期的记录见本仓库 [progress/](../progress/) 和 [docs/](../docs/)。12 月 5 日起改为跟随上游 [Mrioosts/UniXNU-fuxi](https://github.com/Mrioosts/UniXNU-fuxi) 的 iOS 27 路线：系统换成 iOS 27.0.1（24A446），身份是 iPhone 17（V57AP）。iOS 17 上做出来的功能，凡是上游没有的，按“照搬移植、不重写”的原则一个个搬过来。

代码在 [yigezhong011-ops/unixnu-fuxi](https://github.com/yigezhong011-ops/unixnu-fuxi)，每个阶段一个分支：

| 日期 | 分支（最后提交） | 内容 |
|---|---|---|
| 12-05 | `ios27-stage1`（2de7c41） | 板级探针默认打开，内核启动参数压进 1000 字节以内 |
| 12-05 | `ios27-stage2a` / `2b`（7645724 / a8c5dc1） | 去掉重复的 SMMU 锁定义；原生 Wi-Fi（Ath12k）构建流程 |
| 12-05 | `ios27-stage3`（915b311） | 按键、音频运行时的重复符号清理 |
| 12-06 | `ios27-stage3f` … `3j`（139b33a … c300a8d） | 原生 IOHIDEventService 音量键和电源键、音频用户客户端授权、iOS 27 键盘听写修复 |
| 12-06 | `ios27-stage4`（f083829） | 同步 QcomGlink 和上游 ff6b974（锁屏保亮度、Wi-Fi 缓存、温控）；Apple ID 守护进程的 vmm-hide |
| 12-06/07 | `ios27-stage5-bt-120hz`（9990d0b）、`stage5-iris-120hz`（4d5ff56） | 蓝牙（上游 BluetoothProbe + `/arm-io/bluetooth`）、120 Hz 锁定与唤醒加固、QcomIris |
| 12-07/08 | `ios27-stage6-round94`（200dc74） | Apple ID / FairPlay、震动第 1–2 步（HAL Actuator）、USB、QcaBluetooth、120 Hz OLED、音频 HAL、温控 PR #177 |
| 12-08 | `ios27-stage7-baseband`（4bf4673） | 基带桥接（QcomBaseband COACHZ）；ADSP 与基带共享 IPCC SPI 229 中断，两者可以同时工作 |
| 12-08 | `ios27-stage8-bb-adt`（f77078c） | 基带第 1 步：`/baseband` 设备树节点；24A446 基带库扫描（v9–v13） |
| 12-08 | **`ios27-stage8-unified`（e5a088b）** | 当前主线：stage7 全部内容，加上硬件看门狗、停摆检测、定时回 fastboot、USB 工作线程提优先级、震动第 3–4 步、基带第 1 / 1b 步、ADSP 二分参数 |

## 从 iOS 17 搬过来的主要功能

- **Gunyah 硬件看门狗**（`package/FuxiHwdt.inc.c`）：原样移植，改成默认开启（20 s）。
- **线程停摆检测**（`fuxi-hwdt-stall`）：iOS 17 时为 bb117 写的，现在默认 15 s。
- **基带桥接**与 ADSP 共享中断：思路来自 iOS 17；具体实现以上游 QcomBaseband 为准。
- **精简模式**（`lite=1`）的守护进程禁用列表，以及基带开启时保留 CommCenter。
- **USB 全自动测试脚本**（[tools/usb-auto-fastboot-v2.ps1](tools/usb-auto-fastboot-v2.ps1)）：自动找端口；端口坏了自动重启设备；没回到 fastboot 时补发重启命令。

## iOS 17 的结论在 iOS 27 上不再成立的地方

- **Mav16 基带方案**：iOS 27 已经删掉 Mav16 固件目录和 `BBUEUR10` 刷写程序，改走 Mav25。
- **CommCenter 移动数据闸门**：iOS 17 上找到的那个闸门位置只对 iOS 17 有效，iOS 27 要重新找。

## 2026-12-16：阶段收尾，回退 iOS 17

- 原生 Metal 驱动并入合并版，自动测试里画面在动时约 104 fps。
- 声音修好（标签 `sound-ok-20261216`）；震动按 PM8550B 重做；相机能打开但预览是黑的。
- 基带停在：能注册、收过短信、拿到过 IPv4；打电话没有做完。
- 用户决定回退 iOS 17，iOS 27 的代码和记录全部归档。
