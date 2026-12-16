# 小米 13 运行 iOS 27：成果总览（截至 2026-12-16）

> **最新快照（2026-12-16，回退 iOS 17 前）**：[progress/2026-12-16](../progress/2026-12-16/README.md)。基带见 [BASEBAND.md](BASEBAND.md)，相机和震动见 [CAMERA-HAPTICS.md](CAMERA-HAPTICS.md)，原生驱动改动见 [native-metal/](native-metal/)，本地编译改动见 [local-build/](local-build/)。下面的状态表已更新到 12-16。

小米 13（`fuxi`，骁龙 8 Gen 2 / SM8550）上运行 **iOS 27.0.1（24A446）**。系统按 iPhone 17（`iPhone18,3` / `V57AP`）的身份启动，基于 UniXNU 格式 2 设备仓库。

- 上游设备仓库：[Mrioosts/UniXNU-fuxi](https://github.com/Mrioosts/UniXNU-fuxi)
- 我们的完整代码（可直接编译）：[yigezhong011-ops/unixnu-fuxi](https://github.com/yigezhong011-ops/unixnu-fuxi) 日常分支 [`ios27-daily-1210`](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-daily-1210)（12-12 为 `9381df2`），上网试验分支 [`ios27-data-1212`](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-data-1212)
- 本目录：
  - [source/](source/)：相对上游新增或改过的全部文件（我们自己的成果），路径与仓库一致。
  - [BASEBAND.md](BASEBAND.md)：基带全部代码的位置、每一步的结果、iOS 27 系统库扫描结论、下一步。
  - [HISTORY.md](HISTORY.md)：iOS 17 → iOS 27 的移植经过，按阶段排列。
  - [patches-pending/](patches-pending/)：已写好、还没合进主线的补丁。
  - [tools/](tools/)：USB 全自动测试脚本、看板监听脚本。
  - [notes/](notes/)：交接文档等工作记录。
- 当天进度：[progress/2026-12-15](../progress/2026-12-15/README.md)；当前日常镜像源码 [`ios27-merge-1215`](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-merge-1215)，原生 Metal 试验 [`ios27-nm-1215`](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-nm-1215)

不上传的东西：启动镜像、苹果固件（Mav16 / Mav25 bbfw、CommCenter 等）、手机串口原始日志、令牌和设备序列号。

## 功能状态

✅ 可用　⚠️ 部分可用　❌ 不可用　🔧 补丁已写、待实测　❓ 还没测

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 开机、内核、8 核调度、调频、温控 | ✅ | 12-15：关掉内核 UBSan，合入上游 12-15 驱动合集 |
| 显示（DPU 直出）、120 Hz、GPU Metal | ✅ | 原生分辨率 1080×2400，全部直通上屏；Adreno740 PR #35/#37、GopFramebuffer PR #10/#16 已合入 |
| 流畅度 | ⚠️ | 12-16 合并版（原生 Metal）：自动测试里画面在动时约 104 fps（两轮 103.8 / 104.7），晚到帧约 13%；还没到稳定 120，进 Today 页有约 130 ms 停顿。统计口径和 12-15 的 85 fps 不同，不能直接比 |
| 原生 Metal 驱动（NativeMetal） | ✅ | 12-16 已并入合并版；我们的 5 个改动见 [native-metal/](native-metal/) |
| 触摸、物理按键、亮度 | ✅ | 原生 IOHIDEventService 按键；12-16 原生驱动初版曾丢失亮度桥接，已补上代码 |
| 存储：128 GB 持久化 Data 卷 | ✅ | |
| Wi-Fi | ⚠️ | 能用，12-15 修好状态栏图标；开机不一定自动连接，可能要手动连 |
| 浏览器 Safari | ⚠️ | 12-15 打开时偶发整机卡死，原因没有查清 |
| 蓝牙 | ⚠️ | 能搜索、能连耳机；AirPods 开盖弹窗不出现（12-08 的结果，之后没再测） |
| 音频（ADSP） | ✅ | 12-16 用户确认有声音；代码标签 `sound-ok-20261216` |
| 震动 | ⚠️ | 12-16 按 PM8550B 重做，驱动能就绪；有几轮日志没看到播放记录，原因未查清，手感未定稿，见 [CAMERA-HAPTICS.md](CAMERA-HAPTICS.md) |
| 基带：注册、信号 | ✅ | 12-12 起按主线补齐 IPA 配置；12-15 多轮测试里只有一轮基带崩溃，之后没再出现 |
| 基带：收短信 | ✅ | 12-12 第一次收到短信 |
| 基带：发短信 | ❓ | 还没测 |
| 基带：打电话 | ❌ | 12-15 第一次建立 IMS（VoLTE）数据通道，但 IPv6 配置超时，IMS 还没注册；通话声音也还没做 |
| 蜂窝数据（手机上网） | ⚠️ | 12-13 第一次拿到 IPv4；12-15 双向收发都通（收 9690 包、发 7102 包），还没做长时间稳定性测试 |
| Apple ID / iCloud 登录 | ✅ | 12-12 第一次登录成功；需要电脑上的签名中继在运行 |
| App Store | ❌ | 12-15 修好打开就闪退；目前显示“无法连接”，初步定位为手机上的 DNS 查询没有应答 |
| 相机 | ❌ | 12-16 图标能打开，**预览是黑的**；三路供电和传感器地址有应答，相机服务还没跑起来，见 [CAMERA-HAPTICS.md](CAMERA-HAPTICS.md) |
| 视频硬解、Face ID | ❓ | iOS 27 上我们还没有测试记录 |
| 硬件看门狗 + USB 全自动回 fastboot | ✅ | 停摆后自动回 fastboot，定时回和 USB 命令回也正常 |

## 基带进展

**12-12 突破**：按 Linux 主线 `ipa_hardware_config` 和 `ipa_resource_config`（IPA v5.5）补齐 IPA 硬件配置（2f68413）后，基带回应了 AP 的 INIT_MODEM_DRIVER（0x21），之后不再崩溃，第一次收到短信。需要的启动参数：`sheng-ipa-fw=1 fuxi-ipa-hs=1 fuxi-ipa-smp2p=1 sheng-ipa-hw=1`（内核里改成短名 `sif`/`fih`/`isp`/`sih`）。经过见 [progress/2026-12-12](../progress/2026-12-12/README.md) 和 [progress/2026-12-11](../progress/2026-12-11/README.md)。

下面是 12-08 时的记录，保留作历史：

详细说明见 [BASEBAND.md](BASEBAND.md)。

1. **第 1 步（已通过实测）**
   - 设备树加入 `/baseband` 节点，属性值取自苹果 V57AP 原版设备树：`compatible = baseband,n41`，`baseband-chipset = mav25`。工作流同时修改上游 `devicetree.py`，让这个节点真正生成出来。
   - `lite=1` 精简模式下，带 `fuxi-modem` 参数时保留 `com.apple.CommCenter`（第 1b 步）。
   - 结果：CommCenter 正常运行、不崩溃，状态栏出现信号点；内核侧 22 个基带服务全部注册。
2. **卡点**：CommCenter 里的基带管理（ABM）没有给基带上电，`abm-helper` 一直没有启动，桥接被调用次数为 0。
3. **iOS 27 已删除 Mav16**：在 24A446 的系统共享库里查过，基带固件目录只剩 Mav20–Mav25、Mav30，`BBUEUR10`（Mav16 刷写程序）也不在了。所以 iOS 17 时期的 Mav16 方案在 iOS 27 上用不了。
4. **改走 Mav25（V57AP 原生）**：Mav25 的通道名（`pbl / sahara / diag / qmux1 …`）和开机协议（Maverick + sahara）与桥接现有实现一致，传输层不用重写。
5. **第 2 步（补丁已写，待合入）**：Mav25 固件只放在手机本地数据分区，开机时只读挂载到 `/usr/local/standalone/firmware/Baseband/Mav25`，见 [patches-pending/baseband-step2-fw-mount.patch](patches-pending/baseband-step2-fw-mount.patch)。苹果固件不上传。

## 稳定性：t≈55 s 整机停摆

- **现象**：不开基带的镜像 4 次都在开机约 55 s 时整机停住，屏幕、Wi-Fi、USB 串口全部没有响应。开基带的镜像 2 次都没有出现。
- **性质**：CPU0 的定时器中断还活着（硬件看门狗一直有人喂），但所有内核线程都停了。
- **原因定位**：ADSP 探针开机后先等 60 s，再开始加载，这个时刻正好是 t≈55 s。对照测试中把加载关掉（`adsp=1`），手机一直跑到 150 s 也没停。由此确定，不开基带时 ADSP 的 `start()` 会让整机停摆。
- **兜底**：
  - 线程停摆检测默认开启（15 s）：检测到停摆就主动 panic，再由 Gunyah 看门狗重启回到 fastboot，实测有效。
  - 定时器中断级的 `fuxi-auto-fb` 兜底：即使所有线程都停了，到点也一定回 fastboot。
- **下一步**：用 `adsp-stop=4/5/6/7` 逐段二分，找出具体是哪一步。日用镜像保持基带开启，所以日常使用不受这个问题影响。

## 主要启动参数（本仓库新增）

| 参数 | 默认 | 作用 |
|---|---|---|
| `fuxi-modem=15` | 不传即关 | 启动基带桥接；同时让精简模式保留 CommCenter |
| `fuxi-hwdt=<秒>` | 20 | Gunyah 硬件看门狗，咬死后回 fastboot |
| `fuxi-hwdt-stall=<秒>` | 15 | 线程停摆检测，0 为关闭 |
| `fuxi-hwdt-bark=1` | 1 | 咬死前 5 s 打印各 CPU 状态 |
| `fuxi-auto-fb=<秒>` | 不传即关 | 定时回 fastboot（线程版 + 中断级兜底），用于无人值守测试 |
| `fuxi-hap-hal=1` | 不传即关 | 系统震动服务接到 PM8550B 马达 |
| `fuxi-hap-gain` / `fuxi-hap-floor` / `fuxi-hap-min-ms` | 200 / 64 / 15 | 震动强度和最短时长 |
| `fuxi-hap-brake` / `fuxi-hap-vmax-mv` | 3（自动刹车）/ 1200 | 刹车模式和马达电压（上限 2000 mV） |
| `adsp=0..3`、`adsp-stop=<阶段>` | 2 / 关 | ADSP 加载模式；分段停止，用于二分排查 |
| `coachz-report-every=<秒>` | 30 | 基带桥接状态报告的间隔 |

启动参数总长不能超过 994 字节。
