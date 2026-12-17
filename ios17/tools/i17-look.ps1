# i17-look.ps1 -Img X -Name n [-First]: -First 先让当前系统回 fastboot；再启动镜像，等能看时结束（不重启）
param([string]$Img,[string]$Name,[switch]$First)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'
if ($First -and -not ((& $fb devices) -match 'fastboot')) { & "$W\ctl-run.ps1" -Name "${Name}Pre" -Attach -Ios -Timeout 40 -Steps 'wait 1' 2>$null | Select-Object -Last 1 }
$ok=$false; for ($i=0; $i -lt 60; $i++) { if ((& $fb devices) -match 'fastboot') { $ok=$true; break }; Start-Sleep 5 }
if (-not $ok) { 'STOP: not in fastboot'; exit 1 }
Start-Sleep 3
& "$W\i17-test.ps1" -Img $Img -Name $Name -NoWait -MySteps 'wait 100;home;wait 60;key 1;wait 1;home;wait 2;swipe 300 400 60 400 250;wait 2;swipe 60 400 300 400 250;wait 2' 2>$null | Select-Object -Last 4
"exit $LASTEXITCODE $(Get-Date -Format HH:mm:ss)"
$f=(Get-ChildItem "E:\DSH-Fuxi\logs\com3-$Name-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
Select-String -LiteralPath $f -Pattern 'swapstat ok|request_power_change|FuxiButtons\] (rep|usb)' | ForEach-Object { $_.Line.Substring(0,[Math]::Min(120,$_.Line.Length)) } | Select-Object -Last 6
