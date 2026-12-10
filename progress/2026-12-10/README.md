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

## Apple ID（另一个会话负责）

- 签名引擎 fuxi-fpengine 能加载 CoreADI 和 storeapi，在 127.0.0.1:6969 监听。
- 已注入的 6 个进程（accountsd、mobileactivationd、amsaccountsd、akd、appstored、itunesstored）都没有崩溃。
- 还要等真正登录时，看签名请求实际发出的情况。
- Wi-Fi 自动加入正常，手动输密码加入会失败，要等用户在场时抓日志查。

## 其他

- 本地编译加速：设 `ZERO_AR_DATE=1`，让 libArmDTPlatform.a 每次的哈希不变，RELEASE fileset 的缓存才能命中。
- 移植了上游 2d715f4（触摸时立刻唤醒 CPU/GPU 调频）。
- 脚本放在 [`ios27/tools/vm`](../../ios27/tools/vm)，包括本地编译、只读探针和全自动测试。
