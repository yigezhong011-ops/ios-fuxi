# i17-wake.ps1 -Img X -Name n : 熄屏→唤醒两次（USB 电源键）。每段之后滑动一下，看有没有新画面；跑完回 fastboot
param([string]$Img,[string]$Name)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'; $bd='E:\DSH-Fuxi\AGENT_BOARD.md'
if (-not ((& $fb devices) -match 'fastboot')) { 'STOP: 手机不在 fastboot'; exit 1 }
$sw=';home;wait 3;swipe 300 400 60 400 250;wait 2;swipe 60 400 300 400 250;wait 6'
$steps='wait 100;home;wait 90;key 1'+$sw+';key 2;wait 15;key 2;wait 4'+$sw+';key 2;wait 40;key 2;wait 4'+$sw+';key 1;wait 3'+$sw
& "$W\i17-test.ps1" -Img $Img -Name $Name -NoWait -MySteps $steps 2>$null | Select-Object -Last 40
if ($LASTEXITCODE) { "STOP: 启动失败 $LASTEXITCODE"; exit 2 }
& "$W\ctl-run.ps1" -Name "${Name}End" -Attach -Ios -Timeout 40 -Steps 'wait 1' 2>$null | Select-Object -Last 1
$back=$false; for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { $back=$true; break }; Start-Sleep 5 }
if (-not $back) { 'STOP: 15 分钟没回 fastboot'; exit 3 }; "WAKE DONE $Name"
