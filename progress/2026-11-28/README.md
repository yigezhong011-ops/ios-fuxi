# 2026-11-28 进度：基带注册上 4G、卡死原因找到、流畅度提升

系统：iOS 17.7（21H16），机型身份 iPhone 14 Pro（D73AP / iPhone15,2），1179×2556 逻辑分辨率由 GPU 缩放到 1080×2400。内核由我们自己的 CI（[pyhs5g27vr-hue/unixnu-ci](https://github.com/pyhs5g27vr-hue/unixnu-ci)）编译。今天的内核由 Claude 和 Gemini 一起做：Gemini 主要负责分析日志和写补丁，Claude 负责推送 CI、打包镜像和上机测试。

## 今天结束时的状态

boot_b 里刷的是 `eph1-daily-wdnd`（sha256 前 8 位 `ed1c20bf`），19:23 刷入。基带系列（bb7–bb13）只做了临时启动（`fastboot boot`），还没有刷入。镜像不放进仓库。

| 功能 | 状态 |
| --- | --- |
| 静默硬卡死（屏幕不动、串口没输出，约 30 秒后被看门狗拉回 fastboot） | ✅ **找到原因并修好**：GPU 动态调频（`sheng-gpu-dcvs=1`），去掉后连续 797 秒无卡死 |
| 1–4 分钟一次的卡顿/卡死 | ✅ 苹果 watchdogd 造成，`sheng-disable-watchdogd=1` 关掉 |
| 帧率（日常镜像，不带基带） | ✅ p10 71 / p50 85 / p90 91 帧，是目前最好的成绩 |
| 基带 | ⚠️ **注册上 NTT DOCOMO 440-10 的 4G（LTE）**，CS 和 PS 都附着成功；但状态栏还不显示信号，设置里“蜂窝网络”页面是空白 |
| 移动数据 | ⚠️ 原因找到（基带客户端名额用完），修复在 bb12，待测 |
| 带基带时的声音 | ⚠️ 原因找到（CPMS 把 audiomxd 也放了进去，崩溃 29 次），修复在 bb13，待测 |
| 设置里的 Wi-Fi、蜂窝网络入口 | ✅ 入口回来了（MobileGestalt 缓存问题，`fuxi-mg-wipe=1`）；Wi-Fi 页面能打开 |
| 触摸偶尔失灵 | ⚠️ FTM5 触摸屏每 20–30 分钟会静默停止上报；按一下电源键或等一会儿就恢复。bb10 加了 20 秒空闲保活 |
| 电量显示不实时 | ✅ bb10 起每 10 秒刷新一次（原来 60 秒） |
| 不碰手机时发热 | ⚠️ 原因是 CPU 固定在最高频；bb11 改成调速器，不热了，但帧率掉到 p50 38，需要调参 |
| 切换语言后卡住 | ⚠️ 不是内核卡死：切语言触发 SpringBoard 重启后没有重新出图。重启后新语言生效 |
| Safari 网页进程 | ✅ 移植了 Kerfand 2a1c720 的 WebContent Mach 消息过滤修复 |

## 1. 静默硬卡死：GPU 动态调频

- **现象**：日常镜像用一会儿就卡死。没有 panic，串口日志直接停住，约 30 秒后 Gunyah 看门狗把手机拉回 fastboot。
- **排查**：先排除了 watchdogd（它会造成另一种 1–4 分钟的卡死，已关）。Gemini 统计到开着 `sheng-gpu-dcvs=1` 时，GPU 在 140 秒里切了 649 次频率，而且每次卡死都发生在开着它、手机闲置的时候。
- **验证**：同一个镜像只去掉 `sheng-gpu-dcvs`（`daily-wdnd`），连续跑 797 秒（其中闲置 600 秒）没有卡死，帧率反而更高。
- **规矩**：以后新镜像都不加 `sheng-gpu-dcvs=1`。

## 2. 基带：从“搜网中”到注册上 4G

| 版本 | CI 提交 | 做了什么 | 结果 |
| --- | --- | --- | --- |
| bb7 | c71debc / 35764e4 | Mav16 基带固件挂载、ADT 禁用 8 个高负载守护进程、ApplePPM bit 7 | 开机约 20 秒冻住 |
| bb7n0 / bb7j6 | | 去掉 ADT 禁用 / 只禁用 6 个 | 冻住的是 coreduetd、privacyaccountingd 这两个；6 个安全名单可用 |
| bb8 | 9bd8836 | 固件加载完后 +12 秒发 NAS 0x33（漫游下 CS+PS 任意网络）和 DMS ONLINE | +12 秒时 DSP 报 fatal 1 |
| bb9 | 6fec0b0 / c030e6c | 延时改到 +20 秒；关掉每秒约 65 行的基带串口刷屏；CPU 默认 turbo（2803 / 3187 MHz）；Safari 修复 | **注册成功**：NAS 0x24 type-4 主动上报 `T01=01 01 01 02 01 08`，运营商名 “DOCOMO” |
| bb10 | 2db70a5 | 触摸 20 秒保活、电量 10 秒刷新 | 用户反馈“流畅许多” |
| bb11 | ba88c33 | CPU 调速器（`sheng-cpufreq=4`）+ 只读 CPU 空闲计数补丁 | 不发热，闲置 CPU 13–17%，无卡死；帧率 p50 38，偏低 |
| bb12 | 1d185f8 | 基带客户端名额 64 → 128；转发 type-4 NAS 0x24/0x51 主动上报给 CommCenter | CI 编译中 |
| bb13 | fa4499b | ApplePPM 的 `CPMSSupported` 改成数组 `[7, 8]`，只放基带需要的客户端，挡住 audiomxd | CI 编译中 |

要点：

- **机型身份**：D73AP 加一处 libTelephonyUtil 补丁（`dyld_shared_cache_arm64e.07,4c3a508,cb0140f9,0b050014`），`fuxi-modem=15`，Mav16 基带固件放在 Data 分区（固件不放进仓库）。
- **日志陷阱**：COACHZ 的汇总行只解析 type-2 应答，所以注册成功后它仍然写“not registered”。看注册状态要看 NAS 0x24 type-4 的原始 TLV。
- **状态栏没信号的原因**（Gemini 从 bb10 日志确认）：基带的 QMI 客户端名额（`CBQ_MAX_CLIENTS = 64`）在开机 43 秒左右被 CommCenter 用光，`QMI_CTL_GET_CLIENT_ID` 返回 `0x1f`（CLIENT_IDS_EXHAUSTED），CommCenter 随即因 `map::at` 崩溃重启；同时内核没把 type-4 主动上报转给 CommCenter。bb12 两处都改了。
- **移动数据**：`DPM Open Port` 成功，但紧接着 `data port: no client for service 26`（26 = WDA），也是名额用完。数据通道的状态机本来就有，不需要另写。
- **声音**：反汇编 21H16 的 CPMS.framework 发现，`CPMSSupported` 是数字时，只要非零就会把全部 32 个客户端打开（`0xffffffff`），audiomxd 因此拿到空的 powerlevels 字典而崩溃；只有写成数组时才按位打开。

## 3. 流畅度和发热

- **基带串口刷屏**：每秒约 65 行的 COACHZ 日志会拖慢带基带的版本，bb9 起默认安静（`fuxi-modem-quiet=0` 可恢复）。
- **CPU 空转**：带基带后 coreduetd 95% 的空转消失，闲置 CPU 约 5%。
- **发热**：`sheng-cpufreq=3` 是固定最高频，闲着也热。`sheng-cpufreq=4` 是调速器，闲置时 A510 约 1.2 GHz，电池温度 31.5 °C；但滑动时升频不够快，帧率掉到 p50 38，下一步要调升频阈值。

## 4. 构建上的陷阱

- **4k-baseline 第二遍检查**：CI 会对每个补丁做 `git apply --reverse --check`。如果单独插一个补丁到别的补丁的修改范围里，第二遍会失败，要把改动直接写进原补丁。
- **RELEASE LTO 参考构建**没有 `proc_pid` 的声明，补丁里要加 `extern int proc_pid(struct proc *p);`。
- **启动参数**不能超过约 1000 字符，否则 loader 卡住；`use_contiguous_hint=0`、`dk=0`、`sheng-disable-watchdogd=1` 不能删。CI 内核的看门狗参数名是 `fuxi-hwdt=N`。

## 5. 本目录的脚本

所有脚本里的设备序列号、用户名等已替换成占位符。

| 目录 | 内容 |
| --- | --- |
| [scripts/ci-patches/](scripts/ci-patches/) | CI 里应用的补丁脚本和补丁（基带、触摸、电量、CPU 调频、CPMS、Safari 等），大多由 Gemini 编写 |
| [scripts/ci-push/](scripts/ci-push/) | 把补丁推到 unixnu-ci 的脚本（`push_bb*.sh`），每个都先 `DRY=1` 试跑 |
| [scripts/build-image/](scripts/build-image/) | 用 CI 产物打包镜像的脚本（`build-bb*.sh`）和 ADT 工具 |
| [scripts/test/](scripts/test/) | 临时启动测试、刷入、手机状态监视脚本 |

## 6. 致谢

- Safari WebContent 修复移植自 [Kerfand/UniXNU-Fuxi-Arm64e-iOS17](https://github.com/Kerfand/UniXNU-Fuxi-Arm64e-iOS17) 的 2a1c720。
- 基带代码底子来自 Kerfand 和 sheng 的 COACHZ 基带实现；移动数据的等待 WDA 思路参考了 scyx2611/fuxi-ios。
