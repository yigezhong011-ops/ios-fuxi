# ios-fuxi

在小米 13（fuxi，骁龙 8 Gen 2 / SM8550）上运行苹果系统的移植记录。

**当前状态**（2026-12-23）：运行 **iOS 17.7**（21H16），滑动流畅已由用户确认；正在修蓝牙耳机卡死、震动、手电筒和旋转。详见 **[ios17/README.md](ios17/README.md)** 和 [12-23 总结](progress/2026-12-23/README.md)。iOS 27 的成果已归档。

## iOS 17 现在能做什么（2026-12-23）

✅ 可用　⚠️ 部分可用　❌ 不可用　🔧 已写好、还没在手机上验证　❓ 还没测

“用户确认”是亲手试过；“日志”是只看到日志正常。

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 开机、桌面、触摸、按键 | ✅ | |
| 流畅度 | ✅ | 用户确认“特别流畅”。日志上滑动和开应用时平均每秒换画面约 99 次，38 分钟没有变慢；打开应用开头还有小停顿 |
| 原生 Metal 驱动（ZJPMetal） | ✅ | 自己维护的分支，见 [zjpmetal/](ios17/zjpmetal/)；已修打断动画时闪黑 |
| 大小核调度 | ✅ | 内核按小核、快核分两组，今天流畅度提升最大的一项，见 [kernel-1223/](ios17/kernel-1223/) |
| Wi-Fi | ✅ | 开机自动连接，连续 24 次成功（12-20 前后的测试） |
| 基带注册、信号 | ✅ | 日志：能注册上网络 |
| 收短信 | ✅ | 用户确认能弹出并显示 |
| 移动数据 | ⚠️ | 已通，实际走过流量；长时间稳定性还没测 |
| 打电话 | ❓ | 没有完整测过，不算可用 |
| 声音 | ⚠️ | 日志：播放正常、没有报错；还没做听感验收 |
| 蓝牙 | ⚠️ | 能搜索，能弹出耳机配对窗口；**连上耳机后会整机卡死**，正在修 |
| 定位 | ⚠️ | 能用附近 Wi-Fi 定位；卫星定位没完成 |
| 传感器 | ⚠️ | 加速度、陀螺仪、磁力计、光线、靠近都有读数；**横屏旋转还不行**；指南针方向没核对 |
| 震动 | ⚠️ | 马达自检能动；**系统里还没有震感**，正在修 |
| 手电筒 | ❌ | 灯的驱动已就绪；控制中心还没有按钮，正在修 |
| 自动亮度、靠近熄屏 | 🔧 | 内核已编好，还没启动过 |
| USB 截图 | 🔧 | 直通显示时是黑图；修正内核已编好，还没启动过 |
| 天气 | ❌ | 应用能打开，没有数据 |
| Apple ID、App Store | ❌ | 登录还没完成 |
| 相机、Face ID | ❌ | |
| 看门狗、USB 自动测试 | ✅ | 卡死后约一分钟内自动回 fastboot；bootloader 阶段没有看门狗 |

**iOS 27 路线**（12-05 至 12-16）：**iOS 27.0.1（24A446）**，机型身份 iPhone 17（V57AP / iPhone18,3），跟随上游 [Mrioosts/UniXNU-fuxi](https://github.com/Mrioosts/UniXNU-fuxi)。

| 想看什么 | 去哪里 |
| --- | --- |
| 成果总览、功能状态、启动参数 | [ios27/README.md](ios27/README.md) |
| 基带 | [ios27/BASEBAND.md](ios27/BASEBAND.md) |
| 相机和震动 | [ios27/CAMERA-HAPTICS.md](ios27/CAMERA-HAPTICS.md) |
| 原生 Metal 驱动改动和编译脚本 | [ios27/native-metal/](ios27/native-metal/) |
| 本地编译脚本和补丁 | [ios27/local-build/](ios27/local-build/) |
| 测试和抓日志工具 | [ios27/tools/](ios27/tools/) |
| 改过的源码 | [ios27/source/](ios27/source/) |
| 工作记录、逐轮结果 | [ios27/notes/](ios27/notes/)、[12-16 总结](progress/2026-12-16/README.md) |
| 移植经过 | [ios27/HISTORY.md](ios27/HISTORY.md) |
| 可直接编译的代码 | [unixnu-fuxi 的 ios27-fi-1216 分支](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-fi-1216) |

**iOS 17 时期路线**（2026-11-28 的旧状态表在 [docs/history](docs/history/ios17-status-20261128.md)）：
- 系统：UniXNU 加 iOS 17.7（21H16）。
- 机型身份：iPhone 14 Pro（D73AP / iPhone15,2）。
- 内核：我们自己的 CI（[pyhs5g27vr-hue/unixnu-ci](https://github.com/pyhs5g27vr-hue/unixnu-ci)）编译，底子是 Kerfand f0ae963 设备树，再加上我们的补丁。

> 这是实验性移植，不是能日常放心用的系统。镜像里有苹果和第三方的二进制文件，所以不放进这个仓库。

## iOS 27 做到了什么（截至 2026-12-16，已归档）

✅ 可用　⚠️ 部分可用　❌ 不可用　🔧 补丁已写、待实测　❓ 还没测

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 开机、内核、8 核调度、调频、温控 | ✅ | 12-15：关掉内核 UBSan，合入上游 12-15 驱动合集 |
| 显示（DPU 直出）、120 Hz、GPU Metal | ✅ | 原生分辨率 1080×2400，全部直通上屏；Adreno740 PR #35/#37、GopFramebuffer PR #10/#16 已合入 |
| 流畅度 | ⚠️ | 12-16 合并版（原生 Metal）：自动测试里画面在动时约 104 fps（两轮 103.8 / 104.7），晚到帧约 13%；还没到稳定 120，进 Today 页有约 130 ms 停顿。统计口径和 12-15 的 85 fps 不同，不能直接比 |
| 原生 Metal 驱动（NativeMetal） | ✅ | 12-16 已并入合并版；我们的 5 个改动见 [native-metal/](ios27/native-metal/) |
| 触摸、物理按键、亮度 | ✅ | 原生 IOHIDEventService 按键；12-16 原生驱动初版曾丢失亮度桥接，已补上代码 |
| 存储：128 GB 持久化 Data 卷 | ✅ | |
| Wi-Fi | ⚠️ | 能用，12-15 修好状态栏图标；开机不一定自动连接，可能要手动连 |
| 浏览器 Safari | ⚠️ | 12-15 打开时偶发整机卡死，原因没有查清 |
| 蓝牙 | ⚠️ | 能搜索、能连耳机；AirPods 开盖弹窗不出现（12-08 的结果，之后没再测） |
| 音频（ADSP） | ✅ | 12-16 用户确认有声音；代码标签 `sound-ok-20261216` |
| 震动 | ⚠️ | 12-16 按 PM8550B 重做，驱动能就绪；有几轮日志没看到播放记录，原因未查清，手感未定稿，见 [CAMERA-HAPTICS.md](ios27/CAMERA-HAPTICS.md) |
| 基带：注册、信号 | ✅ | 12-12 起按主线补齐 IPA 配置；12-15 多轮测试里只有一轮基带崩溃，之后没再出现 |
| 基带：收短信 | ✅ | 12-12 第一次收到短信 |
| 基带：发短信 | ❓ | 还没测 |
| 基带：打电话 | ❌ | 12-15 第一次建立 IMS（VoLTE）数据通道，但 IPv6 配置超时，IMS 还没注册；通话声音也还没做 |
| 蜂窝数据（手机上网） | ⚠️ | 12-13 第一次拿到 IPv4；12-15 双向收发都通（收 9690 包、发 7102 包），还没做长时间稳定性测试 |
| Apple ID / iCloud 登录 | ✅ | 12-12 第一次登录成功；需要电脑上的签名中继在运行 |
| App Store | ❌ | 12-15 修好打开就闪退；目前显示“无法连接”，初步定位为手机上的 DNS 查询没有应答 |
| 相机 | ❌ | 12-16 图标能打开，**预览是黑的**；三路供电和传感器地址有应答，相机服务还没跑起来，见 [CAMERA-HAPTICS.md](ios27/CAMERA-HAPTICS.md) |
| 视频硬解、Face ID | ❓ | iOS 27 上我们还没有测试记录 |
| 硬件看门狗 + USB 全自动回 fastboot | ✅ | 停摆后自动回 fastboot，定时回和 USB 命令回也正常 |

当天进度见 [progress/2026-12-16](progress/2026-12-16/README.md)。详细成果、基带进展、启动参数见 **[ios27/README.md](ios27/README.md)**。

## 进度记录

- **[时间线](progress/TIMELINE.md)**：从 iOS 16 路线到现在，每天一行。
- **[2026-12-23](progress/2026-12-23/README.md)**：大小核分组、ZJPMetal、传感器；手试问题和原因。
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
