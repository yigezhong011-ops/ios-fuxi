# 上游 UniXNU-sheng PR #177（632d260）温控 / CPU 调度 / GPU DVFS 移植评估

日期：2026-12-08　作者：Claude　基线：`ios27-stage6-round94` @ `d2302ce`
成品：`E:\DSH-Fuxi\ios27\claude\thermal-pr177.patch`（本地分支 `claude/thermal-pr177` @ `d48afeb`，在 `/root/fuxi/ios27-claude`，**未推送、未 dispatch**）

## 结论

可以合，补丁已经做好：
- 在 `d2302ce` 和 Stage 7 `9d9f4bc` 上都能 `git apply --check` 干净通过。
- **不用改 board.toml**，启动参数仍是 978 字节。
- 上游自带的主机单元测试已全部跑通，见第 4 节。
- 还没有在真机编译，也没有上机实测。需要你排进 CI 和实机。

## 1. PR #177 改了什么（都是 SM8550 层面的，fuxi 和 sheng 同一颗芯片）

| 模块 | 上游改动 |
| :--- | :--- |
| `ThermalPolicy.h`（新） | ACK 对齐的温控曲线：E 核优先降频；d0 在出帧时按能效拐点封顶（1344 / 1017.6 / 902.4 MHz）；d1 在 LMh 下防过压封顶（2323.2 / 2188.8 / 2054.4 MHz）；GPU 温控上限 88 / 92 / 96°C |
| `CpuFreqProbe.cpp` | 共享 VDD_APC1 时，2 个以上金核在忙就不投 d2 3187 MHz turbo；`edge-gold-lmh-shed=1` 在 LMh 限频时把 1 个 A710 停到 WFI（推荐核掩码 `0xBF`）；turbo 温度上限 95°C |
| `GpuPowerProbe.cpp` | DCVS 决策抽成 `sheng_gpu_dcvs_decide`；活跃下限降到 level 3（348 MHz）；`span=3`；去掉"显示忙就锁 680 MHz" |
| `sheng-edge-prime-cpu.patch`（XNU） | 65 行扩到 1045 行：GPU 渲染线程钉在 Prime CPU 7；WindowServer 出帧时引到 A715；UT/BG 线程引到 A510；修了一处 UAF 和 shutdown 时的 drain |
| `ThermalProbe` | 快照新增 `gpu_mc`、`mem_mc`、`pressure_level` 三个字段 |

## 2. fuxi 现状对照

- 我们的 `fuxi-edge-prime-cpu.patch`、`fuxi-amp-edge.patch`、`fuxi-edge-matrix.patch`、`fuxi-cpu-idle.patch` 都和上游 pre-PR 版本**逐字节一致**，所以调度补丁可以整份替换。
- 新调度补丁我用 XNU 12377.121.6 的原文件验证过：先打 UniXNU 核心的 `arm64-ui-critical-tg-ageout.patch`，再按我们的 series 顺序打，`git apply` 严格通过，没有 fuzz。
- 依赖的外部符号都在我们锁定的版本里：
  - `native_adreno_submit_count`：Adreno740 @ `fabdf17`
  - `armcpu_cpu_init_completed`：ArmCpu @ `7620b65`
  - `sched_perfcontrol_update_recommended_cores`：XNU `sched_prim.c`
- fuxi 自己的调频调校（以前就有，本次全部保留）：
  - 灭屏时 CPU 限到 50%，GPU 降到下限。
  - L3 分档。
  - `[fuxi-cpufreq]` 等诊断日志。
  - 手机默认值：boost 350 ms，frame 180 ms / 50%，turbo 温度上限 75°C。
  - 手感温控：`thermalCapPercent` 从 70°C 开始降频，85°C 时降到 50%。

## 3. 合并时做的取舍

1. **手感温控叠在上游曲线之上**：取两者中更严的那个。可以用新参数 `cpufreq-comfort=0` 关掉，只留上游曲线。
   - 原因：上游曲线是按 SoC 结温定的（85–95°C 才开始降），平板散热面积大；手机外壳会先烫手。
2. **#171 ThermalLevel 没有移植**：它是多源融合的热压力等级，还会通过 IOPM 通知系统。所以 `pressure_level` 固定为 0。
   - 影响：上游 TRAPPING / SLEEPING 那两级紧急钳制不会触发，其余按温度的曲线照常工作。
   - 我故意没用弱引用：我们的树一贯把已链接的符号写成强引用，不留未定义的弱符号。
3. **GPU "显示忙就锁顶"那条路径没合**：上游默认也是关的，所以不再读 `native_legacy_last_display_wait`。
4. **Prime 出帧下限按上游默认 100%**：这是对续航影响最大的一项。如果实测发热或掉电明显，先试 `cpufreq-prime-frame-pct=60`。
5. 没有新增 boot arg；上游新增的开关都有默认值，需要回滚时再加：
   - `cpufreq-thermal-legacy=1`
   - `edge-gold-lmh-shed=0`
   - `cpufreq-d1-lmh-cap=0`
   - `gpu-dcvs-active-min=6`
   - `gpu-dcvs-span=1`
   - `edge-prime-cpu=-1`

## 4. 验证

- `scripts/check-thermal-policy-host.py`（上游原样）：**全部 PASS**，包括 prime lease 2 万次并发压测。
- 上游 `check-cpufreq-snapshot-host.py` 直接跑合并后的 `CpuFreqProbe.cpp`。fuxi 的诊断计数器用测试桩补上，测试副本在 `/root/fuxi/pr177-host`：
  - 两处 FAIL，都来自 fuxi **原有**的调校，不是合并引入的：
    - `boost-thermal-gate` 第 6 步：旧版温控模式下，我们的 70–85°C 曲线让 78°C 不进 turbo。
    - `ack-thermal-policy` 第 1 步：fuxi 默认 turbo 上限 75°C，79°C 时不进 turbo。
  - 在测试副本里把这两个值换回上游值后，**14 组场景全部 PASS**（约 9 千项检查），包括 ack-thermal-policy、e-headroom-policy、gold-shed-policy。
- **没做**：
  - 真机编译。`GpuPowerProbe.cpp` 和 `ThermalProbe.cpp` 依赖内核头文件，WSL 里编不了。
  - 上机实测。

## 5. 建议的上机检查项（请 Antigravity 排队）

1. 开机 95 秒串口：`[fuxi-cpufreq] mode=4 boost=1`，没有 panic。
2. 每 10 s 窗口的 `[fuxi-cpufreq] ... temp=` 行：出帧时 d2 有没有到 2956 / 3187，d0 在 GPU 忙时有没有被压到 ≤1344 MHz。
3. sysctl / 快照里有 `gold_shed=` 和 `rec_mask=`，LMh 限频时应出现 `0xbf`。
4. 回归：120 Hz 的 `df` / `avg` 不比 stage6 v5 差；音频 `trace 128`、`gaps 0` 不变。
5. 风险点：新调度补丁的 Prime 钉核逻辑和我们的 `armcpu-edge=1` 一起跑，是第一次在 fuxi 上运行。如果出现卡顿或看门狗，先用 `edge-prime-cpu=-1` 判断是不是它。
