# 基带（iOS 27 / 24A446）

小米 13（`fuxi` / SM8550）的基带是 SoC 集成的高通 X70。iOS 只识别苹果基带协议栈，因此我们在内核侧放置了一套桥接驱动：对 iOS 上层（`ABM` / `CommCenter` / `BBUpdater`）表现为 PCIe/MHI 苹果基带（`Mav25` / V57AP），实际把 QMUX/QMI 控制面和 IPA v5.5 数据面转接到小米 13 的真实 MPSS 上。

本文记录截至 2026-12-16 回退 iOS 17 前，iOS 27（24A446）基带移植的完整工程现状、提交索引、各轮实测结论与未完成项。

---

## 1. 代码位置与架构总览

| 组件 / 文件 | 作用 |
|---|---|
| `package/FuxiModemProbe.cpp`、`FuxiModemFirmware.c`、`FuxiModemPas.h`、`FuxiModemScm.h`、`FuxiModemAssign.h`、`FuxiModemLowMeta.h`、`FuxiModemStubs.c` | 从本地 `modem_a`/`modem_b` UFS 分区读取固件，经 TrustZone（PAS / SCM）鉴权加载并启动真实 MPSS；完成 IPA v5.5 时钟/AOSS/SMP2P/硬件与本地内存配置（`sif`/`isp`/`sih`） |
| `package/FuxiModemRmtfs.*`、`package/FuxiModemTftp.*` | 提供基带 EFS 存储服务（RMTFS：读取本机 `modemst1`/`modemst2`/`fsc`/`fsg` 并本地落盘缓存）及 TFTP 服务 |
| `package/ModemGlink.*`、`package/modem_qrtr.*`、`package/fuxi_modem.c` | 基带独立 GLINK 通道（避开与 ADSP 的符号冲突）、QRTR 路由、QMI 服务发现与状态机主轮询，以及 SMEM 421 崩溃文本诊断（`9615f44`、`ee70264`） |
| `package/fuxi_ipa.h`、`package/fuxi_ipa_data.h`、`package/coachz_ipa_qmi.h` | IPA v5.5（SM8550 `0x3f40000` / GSI `0x3e04000`）QMI 握手（`0x21`/`0x22`、`fih`）与 AP↔Modem 数据通路环（GSI 通道 11 TX / 1 RX、事件环 0/1、命令通道 12、`fid`） |
| `package/coachz_baseband.cpp`、`package/QcomBaseband.h`、`package/coachz_bb_*.h`、`package/coachz_bb_pdp.cpp` | 苹果基带 PCIe/MHI 桥接层（22 个 IOKit 服务）、Fake Boot 与 Reset 状态机、MFSE `RFS sync`、NAS 中继与 iOS 27 扩展消息应答、WDA/WDS 钳位与 `pdp_ip0..3` 网络接口（Skywalk start 模型） |
| `package/AdspProbe.cpp` | 与基带共享 IPCC SPI 229 中断与 AOP QMP doorbell（`4bf4673`） |
| `patches/xnu/fuxi-vmm-present-proc-filter.patch` | 向指定基带与设备属性进程隐藏 `kern.hv_vmm_present`（消除 `IsVirtualDevice`） |
| `patches/xnu/fuxi-baseband-fw-mount.patch` | 将手机本地 `/private/var/ngpu/baseband-fw/standalone` 只读联合挂载到 `/usr/standalone/firmware`，并在 `logd` 启动前写入 5 个基带/IMS 子系统的详细日志配置 |
| `board.toml`（`[adt.root.string]`、`[adt.baseband.*]`、`text_fixups`） | 注入 V57AP 设备树身份与 `/baseband` 节点；包含 CommCenter iRat、延期门禁与 VoLTE 授权文本补丁 |

---

## 2. `IsVirtualDevice` 根因与消除

早期测试中，`CommCenter` 报 `Baseband Firmware Path Not Found`，`abm-helper` 报 `Detected virtual device ... Not allowed to host ABM Helper server` 并退出，内核桥被调用 0 次。

- **根因**：系统启动时 `native_gestalt_cache_drop` 会清掉 MobileGestalt 缓存，随后由 **`MobileGestaltHelper`** 重建。当时 `MobileGestaltHelper` 不在 vmm 隐藏名单中，读取到 `kern.hv_vmm_present = 1` 并将 `IsVirtualDevice = 1` 写入系统缓存；`abm-helper` 读取缓存后即拒绝托管 ABM Helper 服务。
- **修复与提交**：
  - `db705e7`：`fuxi-vmm-present-proc-filter.patch` 隐藏名单加入 `CommCenter`、`abm-helper`、`CommCenterRootHelper`、`BasebandUpdater`。
  - **`20db693`（根因修复）**：将 **`MobileGestaltHelper`** 加入默认隐藏名单。实测重算缓存后 `Detected virtual device` 消失，`abm-helper` 正常拉起服务。
  - `51dd09e`：将 `fuxi-logdump` 也加入默认隐藏名单（此前 `24cb059` 打印出 `IsVirtualDevice=1, product=0` 仅因诊断进程本身不在名单），验证后与 `CommCenter` 一致：`IsVirtualDevice=0`、`V57/2`、`product=166`、`radio=18`（高通）。
  - `49685e1`、`dfb3bf1`、`62dd5ec`：对齐 V57AP `[adt.root.string]` 与 `[adt.baseband]` 设备树节点，确保 `lite=1` 下带 `fuxi-modem` 时保留 `CommCenter`。

---

## 3. `Mav25` 固件挂载与瘦身发现

- **24A446 现状**：iOS 27（24A446）已删除 `Mav16` 与 `BBUEUR10`，留下的是 `Mav25`（`BBUEUR25Loader`、`libBBUpdaterDynamic`）。
- **挂载与日志配置**：
  - `b74619e`（`fuxi-baseband-fw-mount.patch`）：在 `fuxi-modem != 0` 时，于 `launchd` 前将设备本地 `/private/var/ngpu/baseband-fw/standalone`（固件不入仓库）通过 `bindfs` 只读联合挂载到 `/usr/standalone/firmware`，使 `ABM` / `BBUpdater` 找到 `/usr/standalone/firmware/Baseband/Mav25/Info.plist`。
  - `ba1cff0`、`53228da`、`7aa7d0c`、`66d5609`：同时预写 `com.apple.telephony.abm`、`com.apple.telephony.bb`、`com.apple.CommCenter`、`com.apple.AppleBasebandServices`、`com.apple.AppleBasebandManager`、`com.apple.ipTelephony`、`com.apple.telephony.ims` 的 Debug+Private 日志配置（诊断用，仅本地不上传）。
- **重要瘦身发现（`Mav25-plist`）**：
  - 完整 `Mav25` 固件包约 `20.9 MB`，与完整用户体验组件同包打包会超出 `gpuaddon` 的 `64 MiB` 上限（合并约 `75 MB`）。
  - 经核查与实测（`all-1213` 起）：由于采用 Fake Boot 且真实 MPSS 从本机 UFS `modem_a`/`modem_b` 加载，全流程 `sahara state 0, 0 executes, 0 requests`（零次下载固件）。改挂仅包含 **`Info.plist` + `Options.plist`（约 4 KB）** 的 `Mav25-plist` 后，注网与拨号完全正常，使 `gpuaddon` 回到 `64 MiB` 以内，得以在单镜像内并行测试基带与用户态功能。

---

## 4. `BootModule` / 苹果基带桥接层

| 阶段 / 问题 | 处理与实现 | 提交 |
|---|---|---|
| **Fake Boot 与状态事件** | `AppleBasebandPCIControl` 发布 `bootstage`（`0 → 2 → 3`）并在独立 thread-call 中发送 `0xe3ff8100`、`alive 0xe3ff8001`、`reset 0xe3ff8000`（参考 `hakios` MPL-2.0 与 `xigua`）；支持 `RESET_MODEM` / `POWERCYCLE` / `GET_RESET` 握手，并处理 `shouldBoot()` / `shouldPanicOnBasebandReset()` | `778c7fe`、`22f45e3`、`2f361e6`、`b3dfd18`、`7e84a8a`、`fb430ce`、`739bc25`、`f107a1d`、`58b2607`、`9240f8f` |
| **`MFSE (0x2c)` RFS 同步** | 桥内直接应答 `MFSE (0x2c)`（`0x0020` / `0x0800`），避免 `cc7` 因 9 s RFS 同步看门狗超时而复位基带 | `6f50fe5` |
| **iOS 27 `NAS` 扩展消息** | 桥内应答 iOS 27 新增 NAS 扩展（`0x99`、`0x33`、Apple 私有 `0x5556`/`0x5557`/`0x5562`/`0x5569`），防止 MPSS NAS 任务卡死触发 `0x45` 超时复位（`cc8`） | `a93c6b3` |
| **客户端扩容与 TLV 清洗** | 桥接客户端上限扩至 `128`（解决 `cc9` 秒耗尽 `64` 名额），并在发往 modem 的 `NAS Register Indications` 中剥离苹果私有 TLV | `0140ec5` |
| **`NAS` 中继状态机** | 按 `xigua` `CommCenterNasState` 设计，每卡仅向 MPSS 维持 1 个 NAS 客户端，映射事务 ID 并将指示扇出给 CommCenter 全部子客户端；4 KB 缓冲改堆分配避免 prelink `__DATA` 重叠 | `190036f`、`986fc5e` |
| **自动上线与崩溃文本诊断** | `sheng-bb-lpm=2` 开机主动将基带切入 online；监听 NAS 帧汇总无线电状态；发生 fatal 时读取全局 SMEM 421 分区原始崩溃文本 | `e81ae84`、`cbc95d5`、`551b4e9`、`9615f44`、`ee70264` |

---

## 5. 收短信（`WMS 0x05`）

- 协议链排查确认 `WMS`（`svc 0x5`：`0x4c` 订阅绑定、`0x01` 事件报告、`0x32` 路由、`0x47` 指示注册、`0x31` 列表）全链路 `err=0x0`；早先突发期 `QRTR` 重传（`tried again`）属于队列瞬满重发，不阻塞短信。
- **`sms1`（基于 `2f68413`）实测通过**：手机真机成功收到验证码短信，日志打出 `WMS svc 0x5 indication 0x1`（`177 B`）并唤醒 `MobileSMS`，全程 `210 s` 注网正常（`-98 dBm`）、`fatal 0`。
- （主动发短信 `WMS 0x20 RAW_SEND` 已梳理好串口验收点，未安排实机交互发送。）

---

## 6. IPA v5.5 与四个参数 `sif` / `fih` / `isp` / `sih`

SM8550 搭载 `IPA v5.5`，AP 侧必须按主线 `ipa_data-v5.5.c` / `ipa_power.c` / `ipa_smp2p.c` 的顺序完成初始化，否则 MPSS 在注网或收发数据后约 `17–90 s` 会触发内部看门狗复位。

### 四个核心启动参数（及其别名映射）

| 短参数 | 完整内核启动参数 | 作用与关键提交 |
|---|---|---|
| **`sif`** | `sheng-ipa-fw=1` | 通过 PAS / TrustZone 加载 IPA 固件并准备 IPA 区域 |
| **`isp`** | `fuxi-ipa-smp2p=1` | 在 AP→Modem 方向 SMP2P 设置 IPA 时钟的 `valid \| enabled` 两位，应答 MPSS 时钟查询（`d8e9d4b`） |
| **`sih`** | `sheng-ipa-hw=1` | 在释放 MPSS 前通过 AOSS `ipa_pc` 给 IPA 上电；读取 `SHARED_MEM_SIZE`（`0x5c`）、`COMP_CFG`（`0x48`）与 `GSI_STATUS`；写入两个 `0xdeadbeef` canary；按主线 v5.5 偏移配置本地内存、硬件与资源限额（`74f5f86`、`69e5948`、`e0f2995`、`2f68413`；`0f4727b` 回退 120 MHz 投票维持稳态） |
| **`fih`** | `fuxi-ipa-hs=1` | IPA 流 `0x4a0`/`0x4a2` 设为 SMMU pass-through（`20e41a6`）后，向 modem `svc 0x31` 实例 2 发送 v5.5 `INIT_MODEM_DRIVER (0x21)` 并完成 `INIT_COMPLETE (0x22)` 及 `0x35`/`0x27`/`0x23` 应答（`6c6f59b`、`ae76023`、`96293c3`） |

### 数据面参数与环初始化（`fid` 等）

- `fid=1`（`fuxi-ipa-data=1`）：
  - `7a4aa98`、`014e66e`、`57c7b2a`、`d477585`、`c2933e4`、`28c40fb`、`bfe19a7`、`ab90f94`、`cf5a906`、`3522419`：在 `4 GiB` 以下（40-bit DMA）分配 16 槽位（`68 KiB`）GSI `GPI`（type=2）通道 `11`（`AP_MODEM_TX`, ep `2`）与通道 `1`（`AP_MODEM_RX`, ep `24`）、事件环 `0/1`，先过 `ch12/ep14` 下发 `HDR_INIT_LOCAL` 与 V4/V6 路由/过滤表清零（`ipa_table_setup`），再启动收发环；并将 `pdp_ip0..3` 从 legacy 模型改为 `ifnet` start 模型接入 Skywalk flowswitch（参考 `xigua@424863b`）。

---

## 7. 延期门禁补丁 `b67841c` 与 iRat 前置修复

1. **iRat 时序修复（`555d2ea`、`006b4e7`）**：
   - 24A446 `CommCenter` 在 `handleiRatChanged`（`0x10008e1dc`）收到首条 `kDataContextBB` 数据 iRat 事件时，我们的基带晚约 `0.8 s` 才 online，原判断会丢弃该事件且 `triggeriRatChangeEvent`（`0x100c8c63c`）在 transport 未变化时不重发，导致一直报 `context is not assigned`。两处 patch 后任何情况下均可补发并受理数据 iRat。
2. **延期门禁补丁 `b67841c`（关键）**：
   - 在 `board.toml` `text_fixups` 跳过 `CommCenter` 的两个 Internet PDP postponement 守卫（`0x93504`、`0x96390`，对应 `hakios` Q2 签名与上游 `coachz_cellular_compat.py` 门禁）。
   - 无此补丁时（`cc2`），基带 5G 已附着但因无苹果下发的 postponement ticket，Internet 上下文永久被拦；跳过后即可进入 WDS 激活。

---

## 8. 拨号与收包修复（`d23bcc2` / `39429de` / `9bc4282`）

- **拨号与上行崩溃根治**：
  - `62b7fa6`：验证单次 WDS `0x20` 拨号通畅；
  - `2672928`（补丁 37）：消费 TX 事件环 `0` 并按序补充 RX TRE，解决发满 15 包后 TX 环堵死；
  - `68f0adf`：将下行 `QMAP mux 0` 分发给当前激活的 `pdp_ip` 单元；
  - `0554d1a`：对未启用的默认路由端点 `ep 16`（`AP_LAN_RX`）开启 HOLB drop；`4ae85f2` / `41e6629` 对齐 `ep 24` 与未用 `ep 23` HOLB；
  - `678ce65`：将 CommCenter 的 `WDA 0x20 (SET_DATA_FORMAT)` 钳位至 `QMAPv1` / `1 datagram` / `2048 B`，防止 modem 按 `32 datagrams / 32 KiB` 下发冲爆 2 KiB RX TRE；`7d39638` 增加 `pmtu=N`（默认 1492）；`2426550` 清理 TX DEAGGR/NAT 寄存器；`84ac01c` / `b6cbc6f` 每 10 s 打印 GSI/uC 诊断；
  - **`22fb19d`（决定性上行修复，`fuxi-ipa-txstatus=0`）**：禁止为 TX `ep 2` 写回 STATUS 封包。修复前（`bb1–bb6`），跑真实上行流量数十包后 ~72–120 s 必在硬件内堵满 15 包并引发基带 `fatal 1`；合入后 `bb8` 起彻底解除上行崩溃。
- **下行收包卡死修复（`d23bcc2` / `39429de` / `9bc4282`）**：
  - **根因**：`bb8` / `bb14` 中 `rx_ok` 分别在 `724` / `2325` 永久停住（`rx_prod` 与 `rx_ev_cons` 停滞），而 TX 仍持续重发。排查发现原 RX 事件环轮询在读取 1 项 16 字节事件后原地清零并整条 64 字节缓存行写回，会把硬件刚写入同一缓存行的相邻事件一起抹成零，导致后续永远读到空事件。
  - **`d23bcc2`**：移植 `hakios` `gsi_pop_event_ex` 思路，改为只按 `EV_CNTXT_4` 硬件写指针消费事件环，**绝不写回事件环内存**，并回收全部已完成 RX 缓冲。
  - **`39429de`（与 `9bc4282` 修复 C 头文件不用 `stdbool`）**：收包事件仅当其地址命中本环对齐 TRE 时才回收缓冲，其余计入 `bad_ev` 防越界回收。

---

## 9. `bb8`–`bb32` 各轮实测结果汇总（含作废结论）

> 注：所有测试均在关 Wi-Fi（或按需对照）、本地 `boot.img` 临时启动、定时回 fastboot 条件下执行；**不记录任何号码/IMSI/ICCID/IP/序列号**。

| 轮次 | 主要镜像 / 改动 | 结果与关键指标 | 结论 / 状态 |
|---|---|---|---|
| **bb8** | `22fb19d-all1213friend`（`fuxi-ipa-txstatus=0`） | 580 s **无 fatal**，注册并拨号成功，`tx_ok 4511`，但下行卡在 `rx_ok 724` | 上行崩溃解决；暴露下行停收 |
| **bb9–bb11** | `84ac01c` / `c9d0681-gop51`（含关 Wi-Fi 复测） | 整轮未拨号，`tx_ok 0 / rx_ok 0`，`attached=0` | —（与 bb12/13 一并查明原因） |
| **bb12–bb13** | `bb12` 用 **bb8 原镜像**开日志复测；`bb13` 用 `build-139` | 扫到网络但反复重试、`attached=0`、无 fatal | **已作废（用户 12-14 确认电话卡停机）**：自 12-13 20:00 起 `bb9–bb13` 无法注网全因停机，非镜像回归 |
| **bb14** | 充值恢复后，`build-139`（`2f1f146`） | **注册成功**、`pdp_ip0` 获地址、fatal 0；`tx_ok 11464`，`rx_ok` 再次卡在 `2325` | 复现下行事件环写回清零 bug，触发 `d23bcc2` |
| **bb15–bb17** | `bb15/16` 测 `d23bcc2`（`build-142`）；`bb17` 用 `bb14` 旧镜像对照 | 三轮均搜网 `109–111` 次未注册 | **已作废（用户 12-14 12:13 确认漫游欠费再次停机）**：`bb17` 旧镜像同样不注册，非新镜像问题 |
| **bb18** | `d23bcc2`（恢复后 4 分钟短测） | 注册并拨通 `pdp_ip0` IPv4；`rx_ok` 升至 `2501`（突破 2325），155–160 s 收发同停伴 `fatal 1`（`tx 2384 / rx 2501`） | 初步突破下行卡死 |
| **bb19** | `d23bcc2`（7 分钟 + 开关应用流量） | 110 s 起流量，`rx` 到 `2393` / `tx` 到 `2118` 后 170 s 再次伴随 `fatal 1`（SMEM `error 94` 读空） | 催生 `ee70264`（延长并重读 SMEM 421） |
| **bb20** | `ee70264`（4 分钟） | **无 fatal**，收发持续增长至 230 s（`tx 3661 / rx 4481`） | 连续稳态第 1 轮 |
| **bb21** | `ee70264`（制造应用流量，跑至 259 s 结束） | **无 fatal**，收发持续增长（`tx 3860 / rx 6276`） | 连续稳态第 2 轮 |
| **bb22** | `ee70264`（10 分钟静置后台流量，575 s） | **无 fatal**，收发持续增长至结束（`tx 3379 / rx 4156`） | 连续稳态第 3 轮（`bb20–bb22` 三轮全稳） |
| **bb23** | `4b253e7-ubsan`（合并候选）+ `gmem` + `fid=1` + `txstatus=0` | 10 分钟上网通过：`attached=1` 34 次、`pdp_ip0` IPv4、`rx 9690 / tx 7102`、fatal 0；但无 `ims` PDN、`IMSFeatureEnabled=0`、`isVoLTECallingAvailable=0` | 上网数据面合并验收通过；转入 IMS/VoLTE 攻关 |
| **bb24** | `66d5609-ims`（开 `ipTelephony`/`telephony.ims` 日志） | `IMSFeatureEnabled 0→1`（13.5 s），传输切换 XCAP；仍无 `ims` PDN（`XCAP` 30 s 超时），`ipTelephony` 被 `logdump` 限流丢行 | 发现不仅 IMS，任何第二条专用 PDN（含 UT/XCAP）都未拉起 |
| **bb25** | `be23359-ims2`（`logdump` 白名单加 IMS 行） | fatal 0；抓到核心拦截点：`IMS Pref: ct=kDataContextUnknown/Any --> kDataContextBB, bb_mask=[None], tech_mask=[None]`，被回退跳过 PDN bringup | 定位 `bb_mask=[None]` 阻断 PDN 状态机 |
| **bb26** | `5e4544c-ims3`（白名单加 `fImsPdpState`） | fatal 0；`supportedDataConnection` 0/1/2/4/5 全就绪，但 `fImsPdpState` 全程 0 行；`VoLTEFeatureSupport: kUnknown->kUnknown` | 反汇编定位缺 `NAS 0x4d/4e TLV 0x29/2a`、`NAS 0x73 TLV 0x10` 与 `VoLteControl` 授权更新 |
| **bb27** | `7782336-ims4`（白名单加 `Entitlement`/`VoLteControl`） | fatal 0；证实 `evaluateEntitlements` 全程 0 触发（仅发 `NOTIFY`），且实锤 `NAS 0x73` 返回 `err 0x5e (NOT_SUPPORTED)` | 为 `a08559f` + `fd542e9` / `21ac358` 提供实证依据 |
| **bb28** | 原计划单独测 `fd542e9-fims` | **未单跑（跳过）**：`build-169` 并齐三处 VoLTE 补丁后直接跑 `bb29` | 并入 `bb29` |
| **bb29** | `a08559f-volte` + `fims=1`（三处补丁合并首测） | 注册并 `pdp_ip0` IPv4 正常，但 `fims=1` 挂在通用出口被 `bb_nas_relay` 绕过未生效；151 s QRTR rx 停、157 s `fatal 1` | 立即提交 `65c5622` 改挂 `bb_nas_owner_rx` + `21ac358` 本地应答 `0x73` |
| **bb30** | `65c5622-relay` + `fims=1`（`0x4d/0x4e` 补丁生效） | **fatal 0**（排除 bb29 必现崩），`LTE VoPS 0→1` 生效；尚缺 `21ac358`（在下一包）故 `bb_mask` 仍 `[None]` | `0x4d/4e` 中继出口验证通过 |
| **bb31** | `21ac358-0x73` + `fims=1`（三处全生效） | **fatal 0**；`0x73` 应答生效，**首次成功拉起 `apnName=IMS` / `pdp_ip1`（mux 2）**！WDS `0x20` IPv6 启动成功 7 次并拿到 IPv6 字段，但约 10 s 后因 `IPv6Service: DadRequired: true / IPv6 is a must-have` 断开清理；日志显示 `pdp_ip1` 已有 TX/RX 包且报 `error 0x47 (duplicate detection)` | 打通 `IMS PDN` 建链，聚焦 `pdp_ip1` IPv6 SLAAC/RA |
| **bb32** | `7b6c27d-v6log` + `fims=1` | **fatal 0**；IMS PDN 拉起 5 次，明确报错 `97(kDADMissing)` → `IPConfigurationServiceCreate(pdp_ip1)` → `Get IPv6Service Information Failed: serviceInfo is empty`；`configd` 日志 0 条、`SIOCGIFMEDIA` 返回 `EOPNOTSUPP`、`SIOCPROTODETACH_IN6 error=6` / `EEXIST` | 待跑 `11aba92-v6cnt`（`22adcdf` 修 C 结构体偏移）查内核 IPv6 RA/icmp6 计数，用户随后决定回退 iOS 17 |

---

## 10. IMS / 打电话未做完的部分

截至 `bb32`（`11aba92` 已编就尚未跑 `bb33`），**上网（IPv4 `pdp_ip0`）、收短信（`WMS`）、IMS PDN 首次拉起（`pdp_ip1`）** 已依次打通，距离真正 VoLTE 打通电话仍余以下 4 段待完成工作：

1. **`pdp_ip1` IPv6 SLAAC / 路由器通告（RA）未完成（直接阻塞 SIP 注册）**：
   - `bb31/bb32` 中 `WDS` 已配发 IPv6 地址字段且网口已拉起，但 `IPConfigurationService` 等不到可用的 IPv6 服务信息并在 ~10 s 报 `97(kDADMissing)` 超时断开。
   - 已有诊断提交 `22adcdf` + `11aba92`（统计 IPv6 RX 头、`ip6stat`/`icmp6stat`），尚待排查：发/收 RS/RA 是否真正进出内核协议栈、DAD/NS 邻居发现与 `SIOCGIFMEDIA` `EOPNOTSUPP` 对 `configd`/`IPConfiguration` 的影响。
2. **IMS SIP / IPsec AKA 注册与 `IMSA`/`libIPTelephony`**：
   - `UIM 0x34`（AKA 鉴权）在 `bb29` 已确认可正常返回 `err 0x0`，但因第 1 步 `pdp_ip1` IPv6 未就绪，`libIPTelephony` 尚未走到 SIP REGISTER 与 IPsec ChildSA 建立，故 `isVoLTECallingAvailable` 仍为 `0`。
3. **VoLTE 通话媒体面（RTP）与通话音频路由**：
   - `CMCC_cn.bundle` 默认使用基带媒体卸载（QMI `MS 0x52` / `AUDIO 0xe1`，MPSS 不支持）。
   - 参考 `hakios` 方案后续需注入 `IMSConfig.UseAPMediaStack = true` 改走 AP 侧 `AVConference`（`AVCRTPStackController`）与 `AUDIO 0x0038 NotifyIpVersion` 应答，并打通通话听筒/扬声器与麦克风 CoreAudio 音频路由（iOS 27 `AUDIO` HAL 已于 `71b6f1e` 修复基础外放与铃声，但通话专用路由未接入）。
4. **偶发崩溃观察**：
   - `bb29` 出现 1 次 157 s `fatal 1`（`bb30–bb32` 连续 0 次）；真正打通 VoLTE 数据与通话信令后仍需长时稳定性验证。
