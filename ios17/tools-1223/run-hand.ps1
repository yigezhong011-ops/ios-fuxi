# run-hand.ps1 -Name <镜像名> -Until HH:mm : 从内存启动，停在桌面，让用户亲手滑；一直记串口日志和"电脑时间,字节数"，到点自动回 fastboot。不刷分区。
param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Until)
$end = [datetime]$Until; $left = [int](($end - (Get-Date)).TotalSeconds)
if ($left -lt 300) { "离 $Until 不到 5 分钟，不启动"; exit 1 }
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
if (-not (& $fb devices)) { 'STOP 手机不在 fastboot'; exit 1 }
$ck = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$PSScriptRoot\log-clock.ps1", '-Name', $Name, '-Until', $end.AddMinutes(2).ToString('HH:mm:ss')
$steps = 'wait 90;home;wait 4;home;wait ' + [Math]::Max(60, $left - 170)
& "$PSScriptRoot\ctl-run-120.ps1" -Name $Name -Ios -Steps $steps -Timeout 300
$l = Get-ChildItem "E:\DSH-Fuxi\logs\com3-$Name-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1
"日志 $($l.FullName)"
if (-not $ck.HasExited) { "对时间程序 $($ck.Id) 会在 $($end.AddMinutes(2).ToString('HH:mm')) 自己退出" }
