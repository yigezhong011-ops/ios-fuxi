# 内核分支

代码在 [unixnu-ci](https://github.com/yigezhong011-ops/unixnu-ci)。`i17-bb13-vs-bb145.patch` 是相对起点 bb145（`182ae7f`）的全部改动。

| 分支 | 提交 | 内容 |
| --- | --- | --- |
| i17-bb1 | `c2be066` | i17-bb1: one default-on switch ipa17 for the five IPA steps, tx status off |
| i17-bb2 | `844a6d9` | i17-bb2: answer MFSE so the RFS sync watchdog stops resetting the baseband (iOS 27 6f50fe5) |
| i17-bb3 | `b9520ce` | i17-bb3: GPU idle rule of UniXNU-sheng 27414a0, CPU frame floor 100 percent, AUDIO NotifyIpVersion of hackios a0b48ed |
| i17-bb4 | `dcddab8` | i17-bb4: keep the LaunchServices store across boots, telemetry services off, sample mobiletimerd too |
| i17-bb5 | `5282dfc` | i17-bb5: modem QRTR link keeps the control packets it owes (RESUME_TX, DEL_CLIENT), bridge requests leave intents free |
| i17-bb6 | `269162d` | i17-bb6: i17-bb5 + per-frame pacing strings |
| i17-bb7 | `0fd1f79` | i17-bb7: i17-bb6 + Adreno740 PR 38 (retry a context read during a TTBR0 switch) |
| i17-bb8 | `cb8f463` | i17-bb8: i17-bb7 + GopFramebuffer 96c18349 again (bb115 port) + 33e1ccb retire fix |
| i17-bb9 | `692acd5` | i17-bb9: i17-bb8 + 22-page pool (8 GiB window), CPU governor of bb147, Adreno740 a8a41de8, arm64 hotpath |
| i17-bb10 | `0afcecd` | i17-bb10: i17-bb9 + GPU governor keeps the top level until the animation after a touch has ended |
| i17-bb11 | `dfb53e7` | i17-bb11: i17-bb10 + the modem proxy vote includes xo.lvl as in Linux, waits for the TCS and reports its result |
| i17-bb12 | `1fb2862` | i17-bb12: i17-bb11 + a crashed modem is restarted and CommCenter runs its bring-up again |
| i17-bb13 | `1f6dbdd` | i17-bb13: i17-bb12 + the crashed modem is shut down with retries (decrypt_shutdown, as in Linux qcom_q6v5_pas.c) |
| i17-hot | `44f2de6` | i17-hot: i17-bb3 + user stacks of backboardd or SpringBoard when they spin (native driver froze after the desktop came up) |

日常候选是 i17-bb9。bb12 / bb13 的基带自动重启还会卡死内核，不要日用。`i17-wipe` 会清数据，不要启动。
