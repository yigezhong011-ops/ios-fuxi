# 12-15 Claude: daily-v2 卡死复现。读串口 100 s → 关掉不读 GapSec 秒 → 再打开看有没有输出 → 等 afb 自动回 fastboot。只 fastboot boot，不刷写。
param([Parameter(Mandatory)][string]$BootImage,[Parameter(Mandatory)][string]$LogPath,[int]$CaptureSeconds=350,[int]$ReturnSeconds=120,[int[]]$ShotAt=@(),[int]$GapSec=140)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; function Test-Fb { [bool]((& $fb devices) -join '') }
if(-not (Test-Fb)){"RESULT ALERT: 手机不在 fastboot";exit 2}
cmd /c "`"$fb`" boot `"$BootImage`" 2>&1" | Select-Object -Last 2; $t0=Get-Date
& "$PSScriptRoot\cap.ps1" -Port COM4 -Log $LogPath -Sec 105
"[$(Get-Date -Format HH:mm:ss)] 读完第一段 $((Get-Item $LogPath).Length) B，停读 $GapSec s"
Start-Sleep $GapSec
$l2=$LogPath -replace '-com\.log$','-com2.log'
& "$PSScriptRoot\cap.ps1" -Port COM4 -Log $l2 -Sec 25
"[$(Get-Date -Format HH:mm:ss)] 重开后 25 s 收到 $((Get-Item $l2).Length) B；COM: $([IO.Ports.SerialPort]::GetPortNames() -join ',')；fastboot: $(Test-Fb)"
if(-not (Test-Fb)){ & "$PSScriptRoot\cap.ps1" -Port COM4 -Log ($l2 -replace 'com2','com3') -Sec ([math]::Max(5,$CaptureSeconds-((Get-Date)-$t0).TotalSeconds)) }
$u=(Get-Date).AddSeconds($ReturnSeconds); while((Get-Date) -lt $u -and -not (Test-Fb)){Start-Sleep 2}
"启动后 $([int]((Get-Date)-$t0).TotalSeconds) s"; if(Test-Fb){"RESULT OK"}else{"RESULT ALERT"}
