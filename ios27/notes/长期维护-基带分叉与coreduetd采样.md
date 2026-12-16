# 长期维护说明：fuxi 基带分叉 + coreduetd 采样清单

> 建立于 2026-12-01。本文记录两条**不再反复讨论**的结论，避免以后每一轮重新论证。

---

## 一、QcomBaseband 是永久分叉，不跟进上游

### 结论

**upstream 轨永久保留 `port-ceb-baseband.py` + 5 个 fuxi 基带补丁，不再试图跟进上游 `QcomBaseband dd0199cf`。**

### 依据

1. **上游定位不是真机**：`dd0199cf` 的 `coachz_baseband.cpp` 文件头自己写着
   `Started only with /chosen/coachz-baseband (tools/xnu_screen.py --baseband)` ——
   它是给 `xnu_screen.py` 模拟器用的桥。
2. **体量与功能差距**：新版 1263 行 / 58 KB，旧版（Kerfand `ceb99ca`）2403 行 / 123 KB。
   新文件里 `bb_lpm` / `0x002d` / `0x002e` / `Operating Mode` / `DMS` **全部 0 命中**；
   sahara 只申请 SBL1（`0x15`），`sendImage` 直接 "accepted and dropped"。
   即：**没有电源管理、没有 QMI 自主请求、不真的推固件**。
3. **平台差异**：UniXNU 官方 SM8550 主力参考板 **UniXNU-sheng（小米平板 6S Pro）是纯 Wi-Fi 平板**，
   没有蜂窝需求；`dd0199cf` 面向的是 Trogdor/Coachz（SC7180）测试桥，
   同类项目 `Trogdor-ipadOS/docs/hardware-tests.md` 也是同样接法。
4. **基线事实**：baseline 的 UniXNU `dec111b` 的 19 个子模块里**没有 QcomBaseband**，
   真机驱动一直是 fuxi 自己用 `port-ceb-baseband.py` 注入进 `device/package/` 的。

### 已在代码中固化

| 位置 | 内容 |
|---|---|
| `bb80`（commit `5069c12`） | 撤掉 7 个 "upstream 轨跳过基带脚本" 的 guard |
| `bb81`（commit `21715cc`） | 6 个基带脚本不再接收 `UniXNU` 根，只改 `device/package/` 那一份 |
| `ios17-grandslam.yml` 第 280 行附近 | 注释写明 "the upstream QcomBaseband dd0199cf is an emulator bridge, not a phone driver" |

### 维护要点

- 真机驱动文件由 `port-ceb-baseband.py` 从 Kerfand `ceb99ca` 拉取写入 `device/package/`，
  文件清单见该脚本的 `NEW` 列表（含 `coachz_baseband.cpp`、`FuxiModemProbe.cpp` 等 38 个）。
- 5 个补丁必须**按顺序**作用于它写出的那一份：
  `fuxi-modem-irqfix.py` → `fuxi-ppm-bb-only.py` → `fuxi-bb-post-online.py` →
  `fuxi-modem-quiet.py` → `fuxi-bb-data-and-ind.py` → `fuxi-hwdt-early.py`。
- **不要再给这些脚本传 `UniXNU` 根**：上游子模块里的同名文件没有 `bb_lpm_answer` 等锚点，
  会让 per-file 断言失败（bb80 的 44 秒失败就是这么来的）。
- 上游 `UniXNU/drivers/QcomBaseband/` 保持原样、不修改、不引用。

---

## 二、coreduetd 97% 空转的 2 秒采样清单

### 背景

- `coreduetd` 用户态 ~97%，`kernel_task` 曾到 46–52%；
- 已做缓解：`zz-protection-class-none.patch` 里豁免 coreduetd 免于 class-D 改写
  （`kernel_task` 52% → ~6%，Settings 能开）；
- **但用户态 97% 仍在**，电量代价没消。

### 要挂的计数器（只采 2 秒，自动打印并关闭，不要常驻刷日志）

按进程名 `coreduetd` 过滤，采以下三组：

#### 1. BSD syscall 计数 + errno（Top 8 `(syscall_num, errno)` 组合）

单独重点计数：

| syscall | 怀疑原因 |
|---|---|
| `open` / `open_nocancel` | 反复打开失败 |
| `stat64` / `lstat64` | 路径探测风暴 |
| `getattrlist` / `setattrlist` | 已知的历史热点（class-D 改写路径） |
| `fcntl` / `flock` | SQLite 锁风暴 |
| `kevent` / `kevent64` / `kevent_qos` | 定时器 0 ms 空转 |
| `__semwait_signal` / `psynch_cvwait` | 锁竞争 |

若文件类 syscall 返回非 0（`EPERM`/`EACCES`/`ENOENT`/`EAGAIN`），
**抓最近 5 条不重复的失败路径**，重点确认是不是 `/var/mobile/Library/CoreDuet` 或 Biome 相关。

#### 2. Mach IPC 与调度（同一 2 秒窗口）

| 计数器 | 用途 |
|---|---|
| `mach_msg_calls` + `mach_msg_errors`（记最后 3 个非 0 返回码） | 区分 `MACH_SEND_INVALID_DEST` / `TIMEOUT` 死循环（XPC 服务缺失） |
| `kevent_calls` + `kevent_zero_return` | 区分 0 ms 定时器导致的调度器空转 |
| `swtch_pri` / `thread_switch` 次数 | 用户态自旋让核 |

#### 3. 兜底分支：判断是不是纯用户态死循环

若 2 秒内 `total_syscalls` 很少（< 几千次）但 CPU 仍 97%，说明**不是 syscall 风暴**：

1. 每 10 ms 采一次该进程主线程的 userland `PC`/`LR`，共 20 次，看是否卡在同一地址；
2. 对照实验：**`SIGSTOP` 冻住 coreduetd**，立刻测桌面帧率与 `kernel_task%` 变化。

### 判读分支

| 现象 | 结论 |
|---|---|
| 文件类 syscall 高频且大量 `EACCES`/`ENOENT` | 缺目录/权限，修路径或补 sandbox |
| `mach_msg` 大量 `INVALID_DEST`/`TIMEOUT` | 缺 XPC 服务，需要拉起对应 daemon |
| `kevent` 大量 0 返回 | 0 ms 定时器空转，需要改超时值 |
| syscall 很少但 CPU 满 | 纯用户态循环，按 §3 采 PC 并考虑限流/冻结 |

---

## 三、当前状态（截至 2026-12-01 13:30 JST）

| 项 | 值 |
|---|---|
| 上游轨道最新 run | bb85 `46575754414`（compile_only=true） |
| `boot_b` | **bb61**（77–83 fps，跑过 6 小时）—— 未动，保底 |
| 已修的上游不兼容 | QcaBluetooth 缺失、AES 锚点、6 个未定义符号、0001 的 patches/* 重复、基带脚本误伤子模块 |
| 自己的 bug（已修） | `find` 假绿、shim 路径写成 `UniXNU/UniXNU`、C++ 注释误写成 `#` |
| 仍待办 | `abandonIfClient` 10 行正式端口替换 weak 守卫、阶段 3 拿 120 帧、0003 蓝牙、WiFi 连接速度 |
