# 无人值守单次测试：手机必须在 fastboot → 临时 boot（不刷写）→ 抓串口 → 等手机自己回 fastboot。
# 镜像必须带 fuxi-auto-fb=150（约 150 s 线程回 fastboot，165 s 硬件看门狗兜底）。
# 结果最后一行：RESULT OK（回到 fastboot）/ RESULT ALERT（没回来，需要人按键）。
param([Parameter(Mandatory)][string]$BootImage, [Parameter(Mandatory)][string]$LogPath,
      [int]$CaptureSeconds = 175, [int]$ReturnSeconds = 120, [int[]]$ShotAt = @())
$ErrorActionPreference = 'Stop'
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
function Test-Fb { return [bool]((& $fb devices) -join '') }
if (-not (Test-Fb)) { "RESULT ALERT: 开始前手机不在 fastboot，不测"; exit 2 }
$t0 = Get-Date
"[$(Get-Date -Format HH:mm:ss)] 启动 $BootImage"
try {
    & 'E:\DSH-Fuxi\ios27\claude\usb-auto-fastboot-v2.ps1' -BootImage $BootImage -LogPath $LogPath -CaptureSeconds $CaptureSeconds -ShotAt $ShotAt
} catch { "[$(Get-Date -Format HH:mm:ss)] 启动/抓取出错：$($_.Exception.Message)"; if (-not (Test-Path $LogPath)) { "RESULT ERROR: 没启动起来（没有日志）"; exit 3 } }
$until = (Get-Date).AddSeconds($ReturnSeconds)
while ((Get-Date) -lt $until) { if (Test-Fb) { break }; Start-Sleep 2 }
$secs = [int]((Get-Date) - $t0).TotalSeconds
if (Test-Fb) {
    "[$(Get-Date -Format HH:mm:ss)] 已回到 fastboot（启动后 $secs s）"
    cmd /c "`"$fb`" getvar current-slot 2>&1" | Select-String 'current-slot'
    "RESULT OK"
} else {
    "[$(Get-Date -Format HH:mm:ss)] 启动后 $secs s 仍未回到 fastboot"
    "RESULT ALERT"
}
