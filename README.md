# ios-fuxi

在小米 13（fuxi，骁龙 8 Gen 2 / SM8550）上运行苹果系统的移植记录。

**当前路线**（2026-12-15）：**iOS 27.0.1（24A446）**，机型身份 iPhone 17（V57AP / iPhone18,3），跟随上游 [Mrioosts/UniXNU-fuxi](https://github.com/Mrioosts/UniXNU-fuxi)。全部成果、功能状态、基带进展见 **[ios27/README.md](ios27/README.md)**，移植经过见 [ios27/HISTORY.md](ios27/HISTORY.md)。

**iOS 17 时期路线**（截至 2026-11-28，下面的表格都是这一时期的）：
- 系统：UniXNU 加 iOS 17.7（21H16）。
- 机型身份：iPhone 14 Pro（D73AP / iPhone15,2）。
- 内核：我们自己的 CI（[pyhs5g27vr-hue/unixnu-ci](https://github.com/pyhs5g27vr-hue/unixnu-ci)）编译，底子是 Kerfand f0ae963 设备树，再加上我们的补丁。

> 这是实验性移植，不是能日常放心用的系统。镜像里有苹果和第三方的二进制文件，所以不放进这个仓库。

## iOS 27 现在能用什么（截至 2026-12-15）

✅ 可用　⚠️ 部分可用　❌ 不可用　🔧 补丁已写、待实测　❓ 还没测

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 开机、内核、8 核调度、调频、温控 | ✅ | 12-15：关掉内核 UBSan，合入上游 12-15 驱动合集 |
| 显示（DPU 直出）、120 Hz、GPU Metal | ✅ | 原生分辨率 1080×2400，全部直通上屏；Adreno740 PR #35/#37、GopFramebuffer PR #10/#16 已合入 |
| 流畅度 | ⚠️ | 12-15 日常镜像：模拟开关应用 56 次平均 85 fps（同驱动的对比镜像上，动画进行中约 97 fps）；稳定 100～120 的目标还没达到，主要差在停顿。12-12 的 91 fps 测法不同，不能直接比 |
| 原生 Metal 驱动（NativeMetal） | 🔧 | 12-15 第一次跑通，画面正常；最好 79 fps，还不如现用驱动，未并入日常镜像 |
| 触摸、物理按键、亮度 | ✅ | 原生 IOHIDEventService 按键 |
| 存储：128 GB 持久化 Data 卷 | ✅ | |
| Wi-Fi | ⚠️ | 能用，12-15 修好状态栏图标；12-15 的日常镜像开机不自动连接，要手动连 |
| 浏览器 Safari | ⚠️ | 打开时偶发整机卡死，原因未知，12-16 起排查；每次恢复固定停约 0.46 s，新旧显卡驱动都有 |
| 蓝牙 | ⚠️ | 能搜索、能连耳机；AirPods 开盖弹窗不出现（12-08 的结果，之后没再测） |
| 音频（ADSP） | ⚠️ | 12-08：开基带时正常，不开基带时加载会让整机停摆；12-09 起先用 `adsp=1` 绕开 |
| 震动 | 🔧 | 有震动但偏弱、有延迟、有拖尾；第 4 步已合入，待手感测试（12-08 的结果，之后没再测） |
| 基带：注册、信号 | ✅ | 12-12 起按主线补齐 IPA 配置；12-15 多轮测试里只有一轮基带崩溃，之后没再出现 |
| 基带：收短信 | ✅ | 12-12 第一次收到短信 |
| 基带：发短信 | ❓ | 还没测 |
| 基带：打电话 | ❌ | 12-15 第一次建立 IMS（VoLTE）数据通道，但 IPv6 配置超时，IMS 还没注册；通话声音也还没做 |
| 蜂窝数据（手机上网） | ⚠️ | 12-13 第一次拿到 IPv4；12-15 双向收发都通（收 9690 包、发 7102 包），还没做长时间稳定性测试 |
| Apple ID / iCloud 登录 | ✅ | 12-12 第一次登录成功；需要电脑上的签名中继在运行 |
| App Store | ❌ | 12-15 修好打开就闪退；目前显示“无法连接”，初步定位为手机上的 DNS 查询没有应答 |
| 相机、视频硬解、Face ID | ❓ | iOS 27 上我们还没有测试记录 |
| 硬件看门狗 + USB 全自动回 fastboot | ✅ | 停摆后自动回 fastboot，定时回 fastboot 也正常；12-15 晚上的测试每轮都正常返回 |

当天进度见 [progress/2026-12-15](progress/2026-12-15/README.md)。详细成果、基带进展、启动参数见 **[ios27/README.md](ios27/README.md)**。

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
