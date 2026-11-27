# 分专题笔记（iOS 16 路线时期）

按主题分组。这些笔记写于 2026-10 到 11 月初，当时用的是 XNU 8796 加 iOS 16 用户态。

## GPU / Metal / Turnip

- [gpu-clock.md](gpu-clock.md)：GPU-CLOCK: fixed A740 level and DDR votes
- [gpu-k1.md](gpu-k1.md)：GPU K1: NativeAdreno kernel compatibility
- [gpu-scanout.md](gpu-scanout.md)：GPU-SCANOUT: finished IOSurface to command-mode panel
- [gpu-translation.md](gpu-translation.md)：GPU translation: first-use UI latency
- [gpu-xnu-plan.md](gpu-xnu-plan.md)：A740 in XNU: milestone 6 implementation and acceptance
- [gpu.md](gpu.md)：Milestone 7b — observed 0097 results and rebuild
- [mesa-port.md](mesa-port.md)：P-MESA: HackiOS ir3 audit
- [metal-gles-route.md](metal-gles-route.md)：CoreAnimation GLES route: iOS 16.7 / 20H392
- [metal-gpu-cache.md](metal-gpu-cache.md)：GPU-CACHE: persistent UI shader products
- [metal-hostimport.md](metal-hostimport.md)：Native Adreno HostImport source increment
- [metal-m6.md](metal-m6.md)：Metal M6 source increment: guarded surfaces and sampled composition probe
- [metal-m6b.md](metal-m6b.md)：Metal M6b: stage-5 dependency acceptance
- [metal-m7.md](metal-m7.md)：Metal M7: bounded layer renderer
- [metal-m8.md](metal-m8.md)：Metal M8: CoreAnimation qualification inventory and M9 plan
- [metal-m9a.md](metal-m9a.md)：Metal M9a: isolated native offscreen CA diagnostic
- [metal-m9b.md](metal-m9b.md)：Metal M9b: lessons from UniXNU's GPU compositor
- [metal-m9c.md](metal-m9c.md)：Metal M9c: QuartzCore precision selection and labels
- [metal-m9d.md](metal-m9d.md)：Metal M9d: QuartzCore vertex descriptors and the next boundary
- [metal-m9e.md](metal-m9e.md)：Metal M9e: NativeMetal CA frontend port and ordered destination reads
- [metal-m9f.md](metal-m9f.md)：Metal M9f: offline QuartzCore pipeline qualification
- [metal-m9g.md](metal-m9g.md)：Metal M9g: display-size isolated CA composition
- [metal-m9h.md](metal-m9h.md)：Metal M9h: display-rate CPU cost
- [metal-m9i.md](metal-m9i.md)：Metal M9i: persistent Vulkan pipeline cache
- [metal-m9j.md](metal-m9j.md)：Metal M9j: opt-in backboardd GPU admission with boot recovery
- [metal-m9k.md](metal-m9k.md)：Metal M9k: mipmapped compositor textures
- [metal-m9l.md](metal-m9l.md)：Metal M9l: multiple color targets and bounded backboardd survey
- [metal-m9m.md](metal-m9m.md)：Metal M9m: render-server startup and entry-point fixes
- [metal-m9n.md](metal-m9n.md)：Metal M9n: survey texture formats and aliased blits
- [metal-m9o.md](metal-m9o.md)：Metal M9o: shared linear texture shadows and lazy line pipelines
- [metal.md](metal.md)：Metal lane M5c: accept the iOS 16.7 descriptor defaults
- [nativemetal-n1.md](nativemetal-n1.md)：NativeMetal N1: iOS 16.7 source port behind the Fuxi gate
- [turnip-t1.md](turnip-t1.md)：Turnip T1: UniXNU nine-patch baseline

## Wi-Fi / 蓝牙

- [wifi-ios.md](wifi-ios.md)：P-WIFI: iOS Wi-Fi interface shim
- [wlan-bt.md](wlan-bt.md)：Lane: Wi-Fi and Bluetooth (WCN7850 "kiwi")
- [wlan-rails.md](wlan-rails.md)：WLAN rail audit and ON-only experiment
- [wlan-w10.md](wlan-w10.md)：WLAN W10: SBL READY to full AMSS over BHIe
- [wlan-w11.md](wlan-w11.md)：WLAN W11: first IPCR / QRTR / WLFW conversation
- [wlan-w12.md](wlan-w12.md)：WLAN W12: WLFW setup and target memory handshake
- [wlan-w13.md](wlan-w13.md)：WLAN W13: RESPOND_MEM audit and small-chunk experiment
- [wlan-w14.md](wlan-w14.md)：WLAN W14/W15: firmware readiness and WLAN start
- [wlan-w16.md](wlan-w16.md)：W16: WLAN_MODE silence, Linux ordering and opt-in IPCR experiments
- [wlan-w9.md](wlan-w9.md)：WLAN W9: POR INTVEC initial value and refusal diagnostics

## 显示、触摸、背光、壁纸

- [backlight.md](backlight.md)：Backlight phase 1: opt-in observation service
- [touch-display.md](touch-display.md)：Touch + display lane (Fuxi, 2026-10-20)
- [wallpaper.md](wallpaper.md)：Wallpaper lane: black lock/home wallpaper, black Settings > About

## 电源、散热、音频、按键

- [audio.md](audio.md)：Audio lane — milestone 1 (research + probes)
- [buttons.md](buttons.md)：Fuxi buttons lane (Power / Volume Up / Volume Down)
- [cooling.md](cooling.md)：Cooling lane: idle heat (P-COOL)
- [thermal.md](thermal.md)：Milestone 7d — use per-sensor VALID on TSENS v2

## 内核、内存、移植

- [kernel-h1.md](kernel-h1.md)：Kernel H1: AMFI queries, container paths and buttons
- [memory.md](memory.md)：Fuxi RAM layout (milestones 7 / 7b)
- [sys-port.md](sys-port.md)：P-SYS: HackiOS system fixes, ported opt-in
- [unixnu-port.md](unixnu-port.md)：P-UNIXNU: driver audit and selective ports
