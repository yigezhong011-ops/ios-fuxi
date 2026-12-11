# 2026-12-11 进展（iOS 27 24A446，小米 13）

源码分支：`yigezhong011-ops/unixnu-fuxi` 的 `ios27-daily-1210`。每一轮都用 `fastboot boot` 测试，带看门狗、自动回 fastboot，并在开机后用 USB 截图确认。

## 基带

| 结论 | 说明 |
|---|---|
| 能注册上网 | 第 43 秒左右注册到 440-20，状态栏出信号 |
| 仍会崩溃 | 注册后 20～25 秒基带崩溃，崩溃原因是 `SFR Init: wdog or kernel error suspected` |
| 已排除 | 内存窗口、IPA 宣告、DMS 0x2e、截图、固件、TFTP/rmtfs、代理投票、DSM/rmtfs 分配、Wi-Fi |
| 主攻方向 | IPA（基带和 AP 之间的数据加速硬件）还没初始化，基带等不到 AP 端的 IPA 驱动 |

IPA 这一线按 Linux 主线 `drivers/net/ipa` 的原文逐步补齐：

| 提交 | 内容 | 实测 |
|---|---|---|
| 07327c8 | `fuxi-ipa-host=0` 不再冒充 IPA 服务 | cc23：注册后崩溃，流畅度 93 fps |
| 20e41a6 | IPA 的两个 SMMU 流 0x4a0 和 0x4a2 设为直通 | cc25 修掉了整机卡死（PAS 15 放行 IPA 后约 6 秒 AP 就卡死） |
| ae76023 | PAS 之后不再读 IPA 固件区 | cc26 修掉了基带线程卡死 |
| 6c6f59b + 96293c3 | 和基带握手：AP 发 INIT_MODEM_DRIVER（0x21，v5.5 各项 TLV） | 0x21 格式已经正确，但基带一直不回 |
| d8e9d4b | SMP2P 加 "ipa" 条目 | AP 端置 0x3；基带端新建了条目但值一直是 0 |
| 69e5948 | 按主线的 `ipa_mem_setup` 设置 IPA 本地内存：清 4 个区、写 15 对校验字、设 LOCAL_PKT_PROC_CNTXT | cc32：GSI_STATUS=1（GSI 已启用），0x21 仍不回 |
| e0f2995 | 读出 IPA 内部小控制器的共享区（UC_SHARED） | cc33：共享区是乱数（c4f47466 63cf8070 …），没有 INIT_COMPLETED，说明小控制器没跑起来，这就是 0x21 不回的最可能原因；第 43 秒注册，第 69 秒崩溃；140 秒的截图状态栏仍显示 5G 满格（可能是崩溃前留下的状态，待查） |
| 2f68413 | 按主线写 v5.5 的 `ipa_hardware_config` 和 `ipa_resource_config` | 待编译 |

第一次读出的 IPA 寄存器：SHARED_MEM_SIZE=0x0a00（偏移 0，大小 20 KiB），COMP_CFG=0x07d10068。读取时没有卡死。

## 流畅度

模拟点开应用 34 次，统计帧数：

| 轮次 | 参数 | 平均帧数 | 卡顿（>100 ms） |
|---|---|---|---|
| perf3 | 我们现在的参数 | **97 fps**（13 次 ≥100，没有低于 60 的） | 2 次 |
| perf1 | 朋友镜像 round202 的参数 | 20 fps | 28 次 |
| perf2 | 只加 `edge-prime-cpu=7` + `jetsam-min-mb=256` | 19 fps | 31 次 |

用户决定流畅度暂时保持现状。朋友镜像的参数不搬：`jetsam-min-mb=256` 把帧数拖到 19 fps，`edge-prime-cpu` 的默认值本来就是 7。他附加包里的传感器配置要靠他自己内核里的代码才能用，上游仓库里没有这部分代码，所以搬不过来。

## 下一步

- cc34（2f68413）：补上硬件配置后，看小控制器能不能启动、基带会不会回 0x21。
- 查主线怎么让 IPA 小控制器启动（固件经 PAS 15 加载，看 ipa_uc.c 和 GSI 固件的启动顺序）。
- 如果还不回，就补主线 `ipa_endpoint_setup` 和 `ipa_table_setup` 里与基带相关的部分。
