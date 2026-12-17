# iOS 17 原生 Metal 驱动

| 版本 | 基线 | 状态 |
| --- | --- | --- |
| nm17b → nm17h | `4462109`（marble / iOS 18 分支） | 真显卡，有画面 |
| nm17k / k2 / k3 | 上游 `9ab2d5a` | **作废**：编进了测试用的假显卡 `MockXnuTransport`，黑屏；当时的 114–115 fps 和耗时数据都不算数 |
| nm17k4 | `9ab2d5a` + 补丁 0001–0006 | 真显卡，用户亲眼确认有画面 |
| nm17k5 | 再加 0007 | 三缓冲 + 120 Hz 节奏控制，已上机；是否更好待数据 |
| （未上机） | 再加 0008 | 节奏控制装好时打一行日志 |

## 补丁

- `patches/nm17h-on-4462109.patch`：nm17h 的全部改动
- `patches/nm17k-series/`：nm17k 系列逐个提交；`nm17k5-on-9ab2d5a.patch` 是到 nm17k5 为止的合并版，`nm17k5plus-*` 多了 0008
- `patches/mesa-85fda3b3-ios17.patch`：Mesa 改动。其中 `nir_opt_loop.c` 的步数上限是 12-17 中午黑屏的修复（`can_constant_fold` 指数递归，backboardd 卡住）
- `build/`：编译脚本，路径按我们自己的虚拟机写，使用前要改

## 教训

1. **4462109 和上游 main 是分叉，不是前后版本。** 移植时要带上分叉一侧已提交的 iOS 适配，不能只导出未提交的改动。
2. `target_os = "macos"` 的条件编译在 iOS 目标下会全部落空，不报错。现在 iOS 目标启用假显卡会直接编译失败，打包脚本也会拒绝没有 `IoKitAdrenoTransport` 的驱动。
3. 黑画面也会计帧。新驱动先看四项：userclient 已打开（`o>0`）、硬件环在走、swap 的 fence 接近 ok、提交计数大于 0，再由人眼确认，最后才测帧数。
