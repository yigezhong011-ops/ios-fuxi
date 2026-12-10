# 2026-12-10 进度（iOS 27.0.1 / 小米 13 fuxi）

## 一句话

晚上做出了合并镜像 `ios27-daily-1210`：把流畅度改进、Apple ID、Wi-Fi 自动加入和基带目前的进展放进同一个镜像。全自动测了 5 轮（d1–d5），每轮都通过。panic 后自动回 fastboot 也做成了，并在手机上验证过。

## 合并镜像 ios27-daily-1210

- 分支：[yigezhong011-ops/unixnu-fuxi `ios27-daily-1210`](https://github.com/yigezhong011-ops/unixnu-fuxi/tree/ios27-daily-1210)，由 `ios27-stage8-unified` 和 `ios27-appleid` 合并而来。
- 编译：在本地 macOS 虚拟机里用 `APPLEID=1` 编。CoreADI 等苹果库只放在本地，不进 GitHub CI。
- 测试方式：全程全自动。
  - 看门狗：开机早期启动，90 秒内没进系统就复位。
  - 定时回 fastboot：330 秒。
  - 串口：全程录日志。
  - 模拟触控：反复点开、上滑关闭应用，共 34 次。

| 轮次 | 首帧（快速连点 / 间隔 1.5 s） | 最长停顿 | 卡顿 > 100 ms | 崩溃 | Wi-Fi | Apple ID 注入 | 回 fastboot |
|---|---|---|---|---|---|---|---|
| d1 | 85 / 400 ms | 331 ms | 12 次 | 无 | 拿到 IP | 6 个进程 | OK |
| d2 | — | 292 ms | 11 次 | 无 | 拿到 IP | 6 个进程 | OK |
| d3 | — | 169 ms | 14 次 | 无 | 拿到 IP | 6 个进程 | OK |
| d4 | — | 266 ms | 14 次 | 无 | 拿到 IP | 6 个进程 | OK |
| d5 | — | 401 ms | 17 次 | 无 | 拿到 IP | 6 个进程 | OK |

流畅度和合并之前的 stage8 是同一水平（上午单独测时卡顿 2–15 次）。锁屏壁纸扩展（AegirPoster / WeatherPoster）的崩溃行以前的日志里就有，不是这次合并带进来的。

## panic 后自动回 fastboot

- 以前的问题：launchd 启动之前如果内核 panic，手机会一直卡住，只能人去按键拉回。原因有两个：`debug=0x14e` 让 panic 后不重启；硬件看门狗要到 launchd 启动前一刻才打开。
- 第一版（`462358b`）：在 panic 处理里挂钩子。没成功，因为 panic 在调到钩子之前就停住了。
- 第二版（`94a1a40`）：看门狗改在 bsd_init 启动；launchd 起来之前设 90 秒期限，launchd 起来后标记一下。实测故意 panic 后，约 110 秒自己回到 fastboot。

## 基带

- 在本地虚拟机里只读分析了 libTelephonyUtilDynamic：iOS 27 先用 MobileGestalt 读出机型，再经"产品 → 基带型号 → 厂商"几张表，确定这台机器用哪家基带。
- 用 fuxi-logdump 在开机时直接打印这些判断：
  - 不隐藏"虚拟机"标志时：IsVirtualDevice = 1，机型信息全是 0，产品编号 0，也就是认为没有基带。
  - 隐藏之后（vmm-hide，CommCenter 看到的就是这样）：机型 V57，产品 166，基带型号 18，厂商 1（高通）。判断正常。
- 结论：电话库对"哪家基带"的判断没有问题。卡点仍然是 iOS 27 的 ABM 从来没有打开我们发布的 AppleBaseband / AppleBasebandPCIControl 设备。

### 晚上：照 iOS 26 的项目做"假启动"（Fake Boot）

参考 [GIT-LINCC/nx789j-hakios-ios26](https://github.com/GIT-LINCC/nx789j-hakios-ios26)。它在 iOS 26 上已经打通了蜂窝网络，架构和我们一样。

- 在本地虚拟机里只读反汇编 libBasebandManager，确认 ABM 的 BootModule 先问 `capabilities::abs::shouldBoot()`：
  - 返回 true：走真正的启动流程（PBL / Sahara 下载固件）。我们的 modem 已经由内核启动过，这条路走不通，29 秒后报 `boot.mod TIMEOUT`。
  - 返回 false：走苹果自带的 "Faking bootup" 路线，只等 AppleBasebandPCIControl 的 `bootstage` 变成 2（AMSS），然后直接走 QMI。
- 我们的 iOS 27（24A446）里，`shouldBoot` 把结果缓存在 libTelephonyCapabilities 的一个可写字节里，前面还有一个 `__cxa_guard` 字节，指令序列和 iOS 26 一模一样。
- 改动（unixnu-fuxi 分支 `ios27-daily-1210`，提交 `778c7fe`）：
  1. 桥接层：AppleBasebandPCIControl 启动时发布 `bootstage = 2`；ABM 打开它之后，在 1、3、5 秒各发一次就绪消息 `0xe3ff8100`（24 字节）。
  2. 内核注入名单加上 CommCenter。libFuxiAppleID 在 CommCenter 里严格核对这 7 条指令，对上了才把 `shouldBoot` 和 `shouldPanicOnBasebandReset` 的缓存字节改成 0，不改任何代码页。
  3. fuxi-logdump 在开机 30 秒和 90 秒时，把注入结果打印到串口。
- 全自动测试 cc2（`fuxi-cc=1`，300 秒后自动回 fastboot）：回 fastboot 正常。
  - 桥接层那一半生效了：`bootstage 2` 已发布。但光靠它不够，仍然 `boot.mod TIMEOUT`。
  - 假启动那一半**这轮没测到**：测试脚本 run-bb-ui.ps1 为了省参数长度，把 `fuxi-no-appleid-fix` 改名成了 `smp`。命令行里本来就有 `smp=1`，所以注入被整个关掉了，CommCenter 没被注入（注入日志 0 行）。
  - 卡在苹果标志不是这次改动造成的：SpringBoard 主线程一直在等 CommCenter，上一轮 cc1 也是这样。
- 明天：测基带时不改名 `smp`，保留注入，再测一轮，看会不会出现 "Faking bootup"。

## 用户上机看到的问题（合并登录镜像 49ef510）

- Wi-Fi 实际已经连上（拿到局域网地址，数据正常收发），但状态栏图标是半透明的。原因是连接由我们的驱动建立，苹果的 wifid 不知道，所以显示"未连接"。手动加入失败也是这个原因。
- Apple ID 登录报"验证失败 / 未知错误"。中继只收到 1 次很小的签名请求，原因还没查清。
- 打开 Safari 后整机卡死：串口在开机约 207 秒时一行打到一半就断了，没有 panic 记录，看门狗把手机拉回了 fastboot。卡死前锁屏壁纸的 WeatherPoster / AegirPoster 在反复崩溃。

## Apple ID（另一个会话负责）

- 签名引擎 fuxi-fpengine 能加载 CoreADI 和 storeapi，在 127.0.0.1:6969 监听。
- 已注入的 6 个进程（accountsd、mobileactivationd、amsaccountsd、akd、appstored、itunesstored）都没有崩溃。
- 还要等真正登录时，看签名请求实际发出的情况。
- Wi-Fi 自动加入正常，手动输密码加入会失败，要等用户在场时抓日志查。

## 其他

- 本地编译加速：设 `ZERO_AR_DATE=1`，让 libArmDTPlatform.a 每次的哈希不变，RELEASE fileset 的缓存才能命中。
- 移植了上游 2d715f4（触摸时立刻唤醒 CPU/GPU 调频）。
- 脚本放在 [`ios27/tools/vm`](../../ios27/tools/vm)，包括本地编译、只读探针和全自动测试。
