# 基带（iOS 27 / 24A446）

小米 13 的基带是 SM8550 自带的高通 X70。iOS 只认苹果自己的基带接口，所以我们在内核里放了一个“桥接”：对 iOS 来说它像一颗 PCIe/MHI 连接的苹果基带，实际把通信转给小米 13 的真实基带。

## 代码在哪里（[source/package/](source/package/)）

| 文件 | 作用 |
|---|---|
| `FuxiModemProbe.cpp`、`FuxiModemFirmware.c`、`FuxiModemPas.h`、`FuxiModemScm.h`、`FuxiModemAssign.h` | 启动小米 13 的真实基带：从 modem 分区读固件，经 TrustZone（PAS / SCM）认证加载，分配内存 |
| `FuxiModemRmtfs.*`、`FuxiModemTftp.*`、`fuxi_rmtfs.h`、`fuxi_tftp.h` | 基带启动时要读写的 EFS 文件服务（RMTFS）和 TFTP 服务 |
| `ModemGlink.*`、`QcomGlink.h`、`QcomQrtr.*`、`modem_qrtr.*`、`ShengQrtr.c` | GLINK 通道和 QRTR 路由，用来和基带里的 QMI 服务通信 |
| `fuxi_ipa.*`、`coachz_ipa_qmi.h` | IPA（基带数据通路硬件）的初始化 |
| `coachz_baseband.cpp` 和 `coachz_bb_*.h` | 桥接本体：模拟苹果基带的 MHI 通道（pbl / sahara / qmux / …），QMUX 帧转发到 QRTR 上的 QMI 服务，sahara 通道接收固件后丢弃；PDP 数据通道、UIM / NAS 探针、eSIM 和 SSCTL |
| `fuxi_modem.c`、`FuxiModemStubs.c` | 状态报告（串口上的 `FUXI_MODEM` / `COACHZ baseband` 行）和日志转储 |
| `BootWatchdogPolicy.c` | 精简模式下，带 `fuxi-modem` 参数时保留 `com.apple.CommCenter`（第 1b 步） |
| `AdspProbe.cpp` | 与基带共享 IPCC SPI 229 中断，ADSP 和基带可以同时工作 |
| [source/board.toml](source/board.toml) `[adt.baseband.*]` | 设备树 `/baseband` 节点（第 1 步） |
| [source/.github/workflows/package.yml](source/.github/workflows/package.yml) | 修改上游 `devicetree.py`，让 `/baseband` 节点真正生成出来 |

## 步骤和结果

1. **第 1 步：设备树节点（已通过）**
   - 属性值来自苹果 V57AP 原版设备树（从苹果 CDN 按范围下载，本地解压后读出）：
     - `device_type = baseband`
     - `compatible = baseband,n41`
     - `class = 3`
     - `default-options = 4`
     - `config`：40 字节
     - 产品节点 `baseband-chipset = mav25`
   - 苹果的 `function-*` GPIO / 电源属性没有加，因为桥接不需要。
   - 上游 `devicetree.py` 原本只生成 `defaults / options / product / buttons` 四个根节点，工作流里用 `sed` 补上了 `baseband`。
   - launchd 只在设备树里有 `/baseband` 时才加载蜂窝版 CommCenter（`_LimitLoadToDeviceTree`）。
2. **第 1b 步：精简模式保留 CommCenter（已通过）**：`lite=1` 会禁用 CommCenter；带 `fuxi-modem` 时跳过这一项。
3. **实测**：
   - CommCenter 正常运行、不崩溃，状态栏出现信号点；
   - 内核侧 22 个基带服务全部注册；
   - 但 ABM 没有给基带上电，`abm-helper` 没有启动，桥接被调用 0 次。
4. **24A446 系统库扫描（CI 上的 probe v9–v13，只读字符串，不提取苹果代码）**：
   - 基带固件目录只剩 `/usr/local/standalone/firmware/Baseband/{IBIS18, ICE18, ICE19, Mav20, Mav21, Mav22, Mav23, Mav24, Mav25, Mav30}`，**没有 Mav16**。
   - Mav16 的刷写程序 `BBUEUR10` 也不在了，留下来的是 `BBUEUR25Loader` / `BBUEUR25UpdateSource`。
   - BBUpdater 不再是独立程序，而是放在共享库 `libBBUpdaterDynamic` 里。
   - Mav25 的开机流程：Loader 推二级引导 → sahara HELLO → 命令模式 → Maverick 协议（取 nonce、EFS 擦除、清单检查）→ 接收基带配置（`send_info_ver` / `sbl_sec_version` / `power_sequence_index` / `coredump_supported` / `bb_version_string`）。
   - MHI 通道名：`pbl | sahara | diag | refs | qmux1 | qmux2 | …`，控制服务 `AppleBasebandPCIControl`，与桥接现有实现一致。
   - Mav25 固件包 `Mav25-2.10.04.Release.bbfw`（在 V57AP 24A446 的 IPSW 里）：27 个文件，包括 `Info.plist`、`Options.plist`、`xbl_sc.elf`、`qdsp6sw.mbn`、`tz.mbn`、`apps.mbn` 等。
5. **结论**：iOS 17 时期的 Mav16 方案在 iOS 27 上用不了，改走 Mav25（V57AP 原生）。桥接的传输层不用重写，缺的是固件，以及让 ABM 开始上电的条件。
6. **第 2 步（补丁已写，待合入）**：[patches-pending/baseband-step2-fw-mount.patch](patches-pending/baseband-step2-fw-mount.patch)
   - 固件只放在手机本地的 `/private/var/ngpu/baseband-fw/`，苹果固件不上传。
   - 开机时只读挂载到 `/usr/local`；系统里没有 `/usr/local` 时，改挂到 `/usr/standalone/firmware`。
7. **下一步**：
   - 抓 CommCenter / ABM 的用户态日志（仓库里已有 `fuxi-logdump.m` 源码，iOS 27 上还没接进系统），找出 ABM 不上电的原因；
   - 然后合入第 2 步，看 BBUpdater 是否开始走 `BBUEUR25Loader`、桥接是否打出 `sahara hello`。

## iOS 17 时期的经验（只当线索）

- 那时基带能读到 SIM 卡、注册上 4G。见 [progress/2026-11-27](../progress/2026-11-27/README.md) 和 [progress/2026-11-28](../progress/2026-11-28/README.md)。
- 移动数据曾被 CommCenter 的 postponement 闸门拦住；iOS 27 要重新找这个闸门。
- QRTR 流控要用信用机制；强制重置会把 GLINK 冻住。
- 内存窗口不能压到基带的内存区，否则约 60 s 后 GLINK 会冻住。
