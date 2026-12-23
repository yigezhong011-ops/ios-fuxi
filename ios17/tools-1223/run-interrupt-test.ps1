# 多划桌面 + 连开 App 并打断动画的测试（12-23 用户要求）。走 ctl-run-120.ps1，跑完自动回 fastboot。
#   run-interrupt-test.ps1 -Name <镜像名> [-Rounds 2] [-SwipeSets 2] [-DryRun]     -SwipeSets 0 = 旧动作     -SoakMin 10 = 连续滑 10 分钟看发热
# 顺序：划桌面 24 下 -> 停 21 秒 -> 打断动画 2 轮 -> 停 21 秒 -> 划桌面 24 下。停顿让手机每 10 秒一行的帧汇总把各段分开（phase-split.py）。
# 坐标是 360x800 点，Dock 的 4 个图标沿用 run-zk7b21-124403 的坐标。home 手势自身约 0.6 s。
param([Parameter(Mandatory)][string]$Name, [int]$Rounds = 2, [int]$Settle = 210, [int]$SwipeSets = 2, [int]$SoakMin = 0, [switch]$DryRun)
$dock = 55, 138, 222, 305; $cut = 0.15, 0.25, 0.35
$goL = 'swipe120 300 400 60 400 260'; $goR = 'swipe120 60 400 300 400 260'; $fastL = 'swipe120 310 400 50 400 130'; $fastR = 'swipe120 50 400 310 400 130'
function SwipeSet {
  # 12 下：惯性没停就反向划；6 下：正常翻页（含最左的今天页）；6 下：短促快划
  $a = @(); foreach ($w in 0.15, 0.3, 0.45) { $a += $goL, "wait $w", $goR, "wait $w", $goL, "wait $w", $goR, "wait $w" }
  foreach ($g in $goL, $goL, $goR, $goR, $goR, $goL) { $a += $g, 'wait 0.7' }
  foreach ($g in $fastL, $fastR, $fastL, $fastR, $fastL, $fastR) { $a += $g, 'wait 0.25' }
  $a + 'wait 0.8', 'home', 'wait 0.8'
}
$s = @("wait 90", "home", "wait $Settle", "home", "wait 2", "home", "wait 21"); $i = 0   # 划之前再回两次桌面，免得还停在锁屏
if ($SoakMin) {   # 连续滑动看发热：划桌面 24 下 + 打断 4 个 App，一圈约 27 秒，中间不停
  foreach ($c0 in 1..[int]($SoakMin * 60 / 27)) {
    $s += SwipeSet
    foreach ($x in $dock) { $c = $cut[$i % $cut.Count]; $i++; $s += "tap $x 735", "wait $c", "home", "wait $c" }
    $s += 'wait 1.2', 'home', 'wait 0.5'
  }
  $Rounds = 0; $SwipeSets = 0
}
if ($SwipeSets -ge 1) { $s += SwipeSet; $s += 'wait 21' }
for ($r = 0; $r -lt $Rounds; $r++) {
  foreach ($x in $dock) {
    $c = $cut[$i % $cut.Count]; $i++
    $s += "tap $x 735", "wait $c", "home", "wait $c"      # 打断打开；打断关闭
  }
  $s += "wait 1.2", $goL, "wait 0.15", $goR, "wait 1.2"   # 惯性没停就反向滑
}
for ($k = 2; $k -le $SwipeSets; $k++) { $s += 'wait 21', 'home', 'wait 0.8'; $s += SwipeSet }
$steps = ($s + $(if ($SwipeSets) { 'wait 21' } else { 'wait 6' })) -join '; '
if ($DryRun) { $steps; return }
& "$PSScriptRoot\ctl-run-120.ps1" -Ios -Name $Name -Timeout 180 -Steps $steps
