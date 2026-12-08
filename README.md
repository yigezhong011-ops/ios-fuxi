# ios-fuxi

在小米 13（fuxi，骁龙 8 Gen 2 / SM8550）上运行苹果系统的移植记录。

**当前路线**（2026-12-08）：**iOS 27.0.1（24A446）**，机型身份 iPhone 17（V57AP / iPhone18,3），跟随上游 [Mrioosts/UniXNU-fuxi](https://github.com/Mrioosts/UniXNU-fuxi)。全部成果、功能状态、基带进展见 **[ios27/README.md](ios27/README.md)**，移植经过见 [ios27/HISTORY.md](ios27/HISTORY.md)。

**iOS 17 时期路线**（截至 2026-11-28，下面的表格都是这一时期的）：
- 系统：UniXNU 加 iOS 17.7（21H16）。
- 机型身份：iPhone 14 Pro（D73AP / iPhone15,2）。
- 内核：我们自己的 CI（[pyhs5g27vr-hue/unixnu-ci](https://github.com/pyhs5g27vr-hue/unixnu-ci)）编译，底子是 Kerfand f0ae963 设备树，再加上我们的补丁。

> 这是实验性移植，不是能日常放心用的系统。镜像里有苹果和第三方的二进制文件，所以不放进这个仓库。

## iOS 17 时期能用什么（2026-11-28 日常镜像 `eph1-daily-wdnd`）

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 开机、桌面、触摸 | ✅ | USB 调试串口（COM3）能实时输出内核日志，也能远程点击和截图 |
| 电源键、音量键、亮度 | ✅ | |
| iPhone 14 Pro 状态栏和灵动岛 | ✅ | 1179×2556 逻辑分辨率，由 GPU 缩放到 1080×2400 |
| GPU（Metal） | ✅ | AdrenoMetal：Metal 转 Vulkan，Turnip 驱动 |
| 应用、小组件、壁纸 | ✅ | |
| 蓝牙 | ✅ | 11-27 修好，扫到 193 个设备 |
| Wi-Fi | ⚠️ | 能扫描网络；11-28 设置里的 Wi-Fi 入口回来了 |
| 蜂窝网络 | ⚠️ | 11-28 注册上 DOCOMO 4G（测试镜像），状态栏还不显示信号，移动数据待测 |
| 帧率 | ✅ | 11-28 日常镜像 p10 71 / p50 85 / p90 91 帧 |
| 卡死 | ✅ | 11-28 找到：苹果 watchdogd 和 GPU 动态调频，两者都已关掉 |
| 音频、相机、传感器、Face ID | ❌ | |

## 进度记录

- **[时间线](progress/TIMELINE.md)**：从 iOS 16 路线到现在，每天一行。
- **[2026-11-28](progress/2026-11-28/README.md)**：卡死原因找到；基带注册上 4G；流畅度、发热、触摸、电量修复。
- **[2026-11-27](progress/2026-11-27/README.md)**：修好蓝牙；基带追平上游并修了一个空转 bug；帧率摸底；直通分析；新增无人值守测试规矩。
- **[每日进度索引](progress/README.md)**：每一天的每个记录文件和标题。

## 仓库目录

| 目录 | 内容 |
| --- | --- |
| [progress/](progress/) | 每日进度：做法、读数、当天用的脚本 |
| [docs/](docs/README.md) | 专题文档（有索引）；[docs/history/](docs/history/) 保存旧版首页，包括 iOS 16 路线和 iPadOS 阶段的说明 |
| [docs-lanes/](docs-lanes/README.md) | iOS 16 路线时期的分专题笔记，按主题分组的索引 |
| [local-workspace/](local-workspace/) | 2026-11-07 上传的本地脚本和补丁（BSD-2-Clause-Patent，只适用于这个目录） |
| [shim/](shim/)、[xnu/](xnu/)、[tools/](tools/) | iOS 16 路线的 loader、XNU 补丁和工具，保留作参考 |

## 相关仓库

| 仓库 | 用途 |
| --- | --- |
| [pyhs5g27vr-hue/unixnu-ci](https://github.com/pyhs5g27vr-hue/unixnu-ci) | 我们的内核和 GPU 插件 CI |
| [Kerfand/UniXNU-Fuxi-Arm64e-iOS17](https://github.com/Kerfand/UniXNU-Fuxi-Arm64e-iOS17) | 上游：fuxi 的 iOS 17 设备树，基带、CPU 调频等代码从这里移植 |
| [ljhhkx529/unixnu-fuxi](https://github.com/ljhhkx529/unixnu-fuxi) | 上游：fuxi 的 iPadOS 移植，有基带注册成功的记录 |
| [UniXNU](https://unixnu.com/zh) | 底层：在非苹果 ARM64 硬件上运行 XNU |
