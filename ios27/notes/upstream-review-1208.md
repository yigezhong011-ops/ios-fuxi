# 上游文档与 Git 核对（2026-12-08 下午，Claude）

只读核对，没有改任何树。对照基准是 Stage 6 `d2302ce`、Stage 7 `9d9f4bc`，以及我的 PR #177 移植 `d48afeb`。

## 各仓库最新状态

| 仓库 | 最新提交 | 和我们的关系 |
| --- | --- | --- |
| UniXNU-sheng | `632d260`（12-07，PR #177） | 已移植成 `d48afeb` |
| UniXNU | `0ae5817`（12-07，文档 #353：启动参数） | 只改文档，没有代码 |
| LLM-Docs | `cc80d23`（12-07，R12 报告回填） | 只改文档 |
| Adreno740 | `fabdf17`（12-07，PR #37） | CI 已固定到这个版本 |
| AdrenoMetal | `bfb49d4`（12-02，#84 合成器 worker 调度、#79 死锁修复） | `Mrioosts/UniXNU` 已指向这个版本 |
| ArmCpu | `7620b65`（12-04） | 一致 |
| GopFramebuffer | `2bb3503`（12-04，120 Hz） | 一致 |
| NativeMetal | `e6fc480`（12-07，#69/#70） | **不适用**：iOS 27 用的是 AdrenoMetal，不是 NativeMetal |
| QcomBaseband | `dd0199c`（11-04） | 之后没有更新 |
| Mrioosts/UniXNU-fuxi | `ee10a27`（12-08 12:04） | 12-07 之后只有 VirtualAudio 反汇编 CI，没有代码改动 |

## 启动参数对照（UniXNU docs/zh/xnu/boot-arguments.md 与 R12 报告）

- 我们的 `kernel_args`（978 字节）和 sheng 参考实现逐项一致。唯一差别是 sheng 自己的 `touch=4`，那是它的触摸硬件专用参数，fuxi 不需要。
- `gpu-preempt`：我们的 `GpuPowerProbe.cpp` 默认就是 2，和文档"板级可设 2"一致。
- R12 报告里的 `vsync=120 vsync-fixed=1 ca-triple-buffer=1 ca-free-wakeup=1` 只出现在 sheng 的 **macOS 27** 参数里，属于 WindowServer/CoreAnimation 的开关，iOS 27 用不上。
- 合成器识别没问题：Adreno740 在 iOS 上编译时选的是 `backboardd`（`NativeAdrenoPublish.cpp:63`）；`fuxi-edge-prime-cpu.patch` 按线程 role 和优先级判断，不看进程名。

## 需要实测确认的一点：GPU 调频默认值随 PR #177 变了

| 参数 | 移植前（d2302ce） | 移植后（d48afeb，跟上游 R12） |
| --- | --- | --- |
| `gpu-dcvs-span` | 1（每 16 ms 判一次） | 3（取约 48 ms 的平均） |
| 升频阈值 | 连续满载 50 ms，需求 ×110% | 连续满载 32 ms，需求 ×115% |
| 降档条件 | 峰值 ≤ 80% | 峰值 ≤ 85% |
| 空闲回落 | 静默 80 ms | 静默 400 ms |
| `gpu-dcvs-active-min` | 无 | 3（348 MHz） |
| 触摸提频（300 ms 内拉满）和唤醒提频 | 有 | **保留** |

R12 的数据来自持续游戏负载。手机 UI 的场景不一样：手指离开后惯性滚动通常持续 0.5–1 秒，会超出 300 ms 的触摸提频窗口。所以建议做一次 A/B 对比：
- 默认值，对比 `gpu-dcvs-span=1`。
- 两次都加 `gpu-perf=1`，在设置列表和桌面上快速滑动然后松手，比较 `[fuxi-gpu]` 掉帧和帧间隔。
- 如果 `span=1` 明显更顺，再把 fuxi 的默认值改回 1。这样做属于板级调参，不算改写上游。

## 结论

上游没有我们还没合入的、和流畅度或稳定性相关的代码。今天能拿到的收益来自已经交付的这几个补丁：PR #177 温控调度、USB 修复、基带 WC 修复、震动。剩下的就是按实机数据调参。
