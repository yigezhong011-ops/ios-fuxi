# 2026-12-15 · iOS 27（24A446）· 小米 13（fuxi）

个人学习移植，本页只写当天实测过的结果；没证实的都标了“未证实”。

## 当天结论

- **日常镜像 daily-v2**：开关应用 85.1 fps，跑满约 6 分钟没有卡死；Wi-Fi 图标在手动连上后显示正常。
- **未解决：打开 Safari 会卡死。** 20:34 那次卡死时用户正在打开 Safari，以前的旧驱动也偶发。自动测试还没重现，根因未知。
- **原生 Metal 驱动（NativeMetal）第一次在 iOS 27 上跑通**：画面正常（发雾已修好），晚上 nm2–nm4 四轮都自动回到 fastboot，没有崩溃；但帧数还不如旧驱动，所以没有并入日常镜像。
- **稳定 100–120 帧的目标还没达到。**

## 帧数（同一套自动开关应用测试，原生分辨率，动画默认速度）

算法：每次打开应用，从首帧到停稳的平均帧数；第二列去掉每次最长的一次停顿。同一镜像两轮之间会差几帧（最多见过约 8 帧）。

| 镜像 | 驱动 | 平均 fps | 去掉最长停顿 | 备注 |
|---|---|---|---|---|
| m1merge | AdrenoMetal/Turnip | 84.1 | 93.6 | 合并基线 |
| daily-v2 | AdrenoMetal/Turnip | 85.1 | 94.2 | |
| base4（e6ab9f5） | AdrenoMetal/Turnip | 84.8 | 93.8 | 与 nm4 同一提交，只差驱动 |
| nm1 | NativeMetal | 约 8 | — | RGhA 半浮点帧缓冲走 CPU 转换，画面发雾 |
| nm2 / nm2 复跑（f94afde） | NativeMetal | 73.1 / 69.6 | 87.4 / 85.1 | 改回 BGRA 8 位，直通上屏 |
| nm3（688e2d2） | NativeMetal | 71.1 | 83.9 | 加共享着色器缓存补丁，没有改善 |
| nm4（e6ab9f5） | NativeMetal | 79.3 | 88.4 | 加诊断 |

动画进行中的逐帧间隔（`phase1-obs=1`，120 Hz 一拍 8.3 ms）：

| | 动画中 fps | ≤1.5 拍 | 2–2.5 拍 | ≥3 拍 |
|---|---|---|---|---|
| 旧驱动（base4） | 96.9 | 80.5% | 16.9% | 3.5% |
| 原生驱动（nm4） | 89.6 | 74.3% | 21.5% | 4.8% |

## 查清的事

1. **Safari 恢复时固定停约 0.46 s，新旧驱动都有**（base4、daily-v2、nm2–nm4）。停顿期间 Safari、WebKit、SpringBoard、backboardd 的 CPU 和 GPU 都接近空闲，所以不是编译着色器，是在等某个信号；等什么未证实。和“打开 Safari 卡死”是不是同一个原因也未证实。
2. **刚点开应用时 0.16–0.22 s 的停顿是 SpringBoard 主线程 CPU 跑满**，新旧驱动都有。上游、K90、Mrioosts 的仓库里没找到现成补丁。
3. **没有大停顿时，旧驱动的单次成绩已经在 102–117 fps**，主攻方向是消停顿。
4. **`gpu-dcvs=0` 不能用**：GPU 留在最低档，85.1 → 61.1 fps。
5. 上午的对照：`gpu-prime=0`、`fuxi-vblank`、`wallpaper-freeze` 都没有稳定收益；关 UBSan + `tu-debug=gmem` 掉帧较少，已进合并镜像。低分辨率方案不采用。

## 原生驱动改了什么（unixnu-fuxi 分支 `ios27-nm-1215`）

| 提交 | 内容 |
|---|---|
| f94afde | NativeMetal（marble 移植版 4462109，含上游 PR 71/73）的构建脚本；关 EDR/半浮点帧缓冲；120 Hz DisplayLink；默认动画速度 |
| 688e2d2 | 内核补丁 metal-cache-access（原样搬自 marble）：沙盒内进程共用一个着色器缓存目录 |
| dfe5eb4 | 打印 GopFramebuffer 的逐帧间隔 |
| e662aad | 停顿采样覆盖整个打开过程 |
| be82494、e6ab9f5 | 停顿时打印 CPU 用得最多的进程；采样表改为动态申请 |
| 8b5324b | 长停顿时打印 Safari/WebKit/SpringBoard/backboardd 的线程栈（已推送，还没上机） |

## 踩过的坑

- 内核 `__DATA` 快满了，加约 20 KB 静态表就会链接失败（`Native __DATA overlaps a retained segment`），大表用 `IOMallocZeroData`。
- 本地编译脚本只编远端分支上的提交，忘了推送就会编出旧版本。
- `fc=1` 的镜像必须带 `udid-version=2`，否则会停在苹果标。
- iOS 27 的 CoreAnimation 会选 RGhA 帧缓冲，原生驱动下必须关掉，否则又慢又发雾。

## 上游和其他机型（23:00 复查）

- UniXNU 的 fuxi 档案提到 Safari 慢帧多半是在 GPU 队列里排在别的进程后面；这和我们看到的“全链路空闲”不是一回事。
- K90（hackios）的 Safari 记录是画面花块和闪烁，没有卡死。Kerfand 修过第三方应用网页白屏（bindfs 卷 UUID），不是这个问题。
- 没有找到 Safari 卡死的现成修复。

## 明天

1. 连 Wi-Fi、反复打开 Safari 加载网页、全程录串口，先重现卡死。
2. 上机 8b5324b，看 Safari 停顿时各线程停在哪里。
3. 原生驱动：缩小动画中约 7 fps 的差距；明显好过旧驱动再考虑并入日常镜像。
