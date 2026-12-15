# 12-14 Claude：只做一件事——通过手机内核的 USB 控制串口（VID 1209 / PID 316D，通常是 COM4）发 SXNU1 REBOOT-FASTBOOT，
# 然后等手机出现在 fastboot。函数直接取自 usb-auto-fastboot-v2.ps1，不刷写、不启动任何镜像。
# 用法：powershell -NoProfile -File E:\DSH-Fuxi\ios27\claude\send-reboot-fastboot.ps1
param([string]$ComPort = 'auto', [string]$Serial = '<fastboot-serial>', [int]$WaitSeconds = 40)
$ErrorActionPreference = 'Stop'
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$src = Get-Content (Join-Path $PSScriptRoot 'usb-auto-fastboot-v2.ps1') -Encoding UTF8
$start = ($src | Select-String -Pattern '^function Get-Crc').LineNumber
$end = ($src | Select-String -Pattern '^# One REBOOT-FASTBOOT through').LineNumber
Invoke-Expression (($src[($start - 1)..($end - 2)]) -join "`n")

if (Wait-Fastboot 3) { Write-Output '手机已经在 fastboot，不用发。'; exit 0 }
$ports = @(Wait-SxnuPorts 10)
if (-not $ports.Count) { Write-Output '没有 SXNU 控制串口（内核没在跑，或 USB 没接好）：只能人工长按电源 + 音量下进 fastboot。'; exit 2 }
foreach ($p in $ports) {
    try { Send-RebootFastboot $p; break } catch { Write-Output "${p}: $($_.Exception.Message)" }
}
if (Wait-Fastboot $WaitSeconds) { Write-Output 'FASTBOOT OK'; exit 0 }
Write-Output "发了命令但 $WaitSeconds 秒内没进 fastboot：等它重启完、COM 口重新出现后再跑一次本脚本。"
exit 1
