# 2026-12-12 进展（iOS 27 24A446，小米 13）

源码分支在 `yigezhong011-ops/unixnu-fuxi`：日常分支 `ios27-daily-1210`、Apple ID 分支 `ios27-appleid-1212`（已合进日常分支）、上网试验分支 `ios27-data-1212`。

每一轮都用 `fastboot boot` 测试，带看门狗和自动回 fastboot，用 USB 截图确认进了系统。苹果的二进制文件（基带固件、Apple ID 相关的库）只放在本地，不进 git，也不进 CI。

## 今天的结果

| 项目 | 结果 |
|---|---|
| 基带 | **不再崩溃，第一次收到短信**。整轮 570 秒没有基带崩溃，状态栏显示 5G 满格 |
| Apple ID | **第一次登录成功**。同一次开机里信号和 Wi-Fi 也都在 |
| Wi-Fi | 日常镜像开机自动连接正常。测试镜像为了腾启动参数空间，关掉了自动连接，所以测试时没有 Wi-Fi |
| 流畅度 | 91 fps（merge2），比较稳定。登录 Apple ID 后，首次 iCloud 同步加上备份进程崩溃循环，会掉到 82～86 fps，原因已找到并修复 |
| 手机上网 | 网卡已接进系统网络栈。数据通道修了第二轮，待测。测试卡在日本漫游，没开漫游流量 |

## 基带：IPA 硬件配置补齐后不再崩溃（2f68413）

昨天的结论是基带等不到 AP 端的 IPA（基带和 AP 之间的数据加速硬件）初始化，大约 20 秒后崩溃。今天按 Linux 主线 `ipa_hardware_config` 和 `ipa_resource_config`（IPA v5.5）补上了这几项：COMP_CFG、QSB 读写上限、计数器分频、脉冲粒度，以及 5 类源资源和 3 类目的资源的上下限。

| 轮次 | 镜像 | 结果 |
|---|---|---|
| cc32 | 69e5948 | GSI 已启用，基带不回 0x21，第 67 秒崩溃 |
| cc33 | e0f2995 | IPA 内部小控制器的共享区是乱数，第 69 秒崩溃 |
| **cc34** | **2f68413** | **基带回了 INIT_MODEM_DRIVER（0x21）**，之后又依次要 0x35、0x27、0x23，我们都回成功。288 秒没有崩溃 |
| sms1 | 2f68413 | **收到短信**（WMS 指示，177 字节），用户在手机上确认。570 秒没有崩溃 |
| cc35 | 0fb5099（IPA 时钟按主线投到 120 MHz） | 开机卡死。原因是一次投票的命令太多，写缓冲区放不下，IPA 没有时钟就把总线卡住了。已经回退（0f4727b） |
| merge2 | 2f68413，跑应用测试 | 91 fps，卡顿 7 次，没有崩溃，注册 440-10 |
| aid1 | 6575f40（Apple ID 分支） | 没有崩溃，注册 440-10 |

需要的启动参数：`sheng-ipa-fw=1 fuxi-ipa-hs=1 fuxi-ipa-smp2p=1 sheng-ipa-hw=1`。启动参数最多 994 字节，所以内核里的参数名改成了短名 `sif`、`fih`、`isp`、`sih`。

还没做或还没测：发短信、打电话、长时间稳定性。IPA 内部的小控制器还是没跑起来，但握手不需要它。

## Apple ID：登录成功

- 分支 `ios27-appleid-1212`（6575f40）= 0f4727b 加上上游 Mrioosts 的 8fd7fdc、1a784ae、49dc0ad：FuxiAppleID.mm 和 fuxi-fpengine.mm 换成上游版本，`com.apple.fairplayd.H2` 从开机精简列表里拿掉，另加 `fuxi-adhoc-appbundles.patch`。Gemini 整理成补丁。
- 第一次登录报"连接 iCloud 服务器超时"，原因是电脑上的签名中继在虚拟机重启后没有自动起来。重新启动中继和端口转发后，登录走到了"输入其他 iPhone 的密码"这一步。这一步要用 iPhone 的安全芯片，小米 13 上会一直转圈，跳过之后就登录成功了。
- 登录签名（Anisette）在手机本地生成，只用到 `libCoreADI.so` 和 `libstoreapi.so`。朋友镜像里的 `libCoreFP.so` 是 App Store 下载才用的，登录用不到。
- 已经合进日常分支：82e2542。

### App Store（还没通）

App Store 显示"无法连接"。它需要 `sapd`、四个 SAP 资源文件，以及从新源码编出来的 fuxi-fpengine（`GET /store` 加 sapd 守护）。打包选项已经加好（4910bef，`--sapd-bin` 和 `--sapd-home-dir`，不传这两个参数时对镜像没有任何影响），文件也已经放在本地虚拟机里，还没编、还没测。

另一个问题是放不下：`libCoreFP.so` 有 8 MB，放进附加包后，测试镜像里的 FAT 分区（132 MiB）就装不下基带固件了，打包时报 `mcopy: Disk full`。为此在 `prep-boot-img.py` 加了 `--addon-remove` 选项，并把这两个文件从本地 Apple ID 目录里移走了。

## 流畅度

模拟点开应用 34 次，统计帧数：

| 轮次 | 镜像 | 平均帧数 | 卡顿（>100 ms） | 说明 |
|---|---|---|---|---|
| merge2 | 2f68413 | 91 fps | 7 次 | |
| perf4 | 7540876（日志限频 + backboardd Metal FIFO 死锁修复，移植自上游 760e54d） | 87 fps | 10 次 | 电量 7%，不可信 |
| full1 | 82e2542（加 Apple ID） | 82 fps | 11 次 | 登录后首次 iCloud 同步，备份进程崩了 7 次，CPU 最高 91°C |
| pr37a | 4910bef + Adreno740 PR #37 | 86 fps | 8 次 | 显卡没出错，最高 93°C |

### Adreno740 PR #37 其实一直没进镜像

`03-build.sh` 会把显卡驱动切到 fabdf17（PR #37），但 UniXNU 的 `unixnu fetch` 接着跑了 `git submodule update`，又把驱动按索引里记的版本还原回 a8a41de（PR #36）。所以 12 月 7 日以后的本地镜像，用的一直是旧驱动。

修法：在 `03-build.sh` 里加了 `ADRENO_PR37=1` 开关，打开后用 `update-index` 把索引里的驱动版本也改成 fabdf17，这样就不会被还原了。已经确认编出来的驱动停在 fabdf17。PR #37 的 4 项设置默认都是开着的，不占启动参数。

### 备份进程崩溃循环（9381df2）

开机精简列表里写的是 `com.apple.mobile.backupd`，但 iOS 27 里这个服务已经改名叫 `com.apple.backupd`（已在 24A446 的 `xpc/os-launchd.plist` 里核对）。所以它从来没被关掉，登录后不断崩溃重启，系统还要不断给它写崩溃报告。名字已经改了，下一版镜像（同时带 PR #37）正在编译。

### 上游还没合的部分

- **多传感器温控（b0ec0b9 + 760e54d 的 ThermalLevel）：** 75°C 就开始收紧超频，我们现在是 95°C。下一步在试验分支上测。
- **待机省电轮询：** 省电用的，对流畅度没用，以后再合。
- **NativeMetal 的性能提交：** 那是另一套图形后端，我们现在没用。
- **切成 iPhone 17 分辨率（1206×2622）：** 和原生分辨率直出冲突，不合。

## 手机上网（试验分支 ios27-data-1212）

| 提交 | 内容 | 实测 |
|---|---|---|
| 7a4aa98 | Gemini 的 IPA v5.5 数据通道（GSI 通道 11 发、通道 1 收，靠 `fuxi-ipa-data=1` 打开）。另外把 pdp_ip 网卡从旧的 legacy 发包模式改成 start 模式，这样 Skywalk 才会给它接 flowswitch（参照 breezeczz/unixnu-xigua 424863b） | 编过 |
| 014e66e | 按主线 `gsi.c` 修正：通道类型 GPI=2、QOS、GPI scratch（max_outstanding_tre = tlv_count×16，阈值写在高 16 位）、事件环的 MODT/MODC 以及 CNTXT_10～13、门铃只写 DOORBELL_0 | data1：**pdp_ip0～3 已接上 flowswitch**；数据环的内存用 `IOMallocContiguous` 申请失败 |
| 57c7b2a | 换成和基带安全页相同的申请方法（`inTaskWithPhysicalMask`），地址限定在 4 GiB 以下，因为 IPA 的 SMMU 直通只覆盖 0x80000000～0xffffffff | 编译中 |

测试用的中国移动卡在日本漫游，没开漫游流量，所以 CommCenter 没有发起数据连接。能验证到的只是"手机内部的数据通道能建起来"。

## 其他

- E 盘空间不够：删了 WSL 临时目录里 63 个旧测试的打包目录，Gemini 又清理了一批（E 盘可用空间升到大约 40 GB）。
- 分工：Claude 负责基带、编译和测试手机；Gemini（Antigravity）负责分析日志、查上游、核对补丁，以及 Apple ID、Wi-Fi 和清理磁盘。
