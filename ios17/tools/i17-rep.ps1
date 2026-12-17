# i17-rep.ps1 -Img X -Name n -N 2 : 同一镜像用 i17-abab 的动作连跑 N 轮；任何一步异常就停，最后停在 fastboot
param([string]$Img,[string]$Name,[int]$N=2)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'; $bd='E:\DSH-Fuxi\AGENT_BOARD.md'
if (-not ((& $fb devices) -match 'fastboot')) { 'STOP: 手机不在 fastboot'; exit 1 }
$apps = ''; foreach ($x in 55,138,222,305) { $apps += ";tap $x 735;wait 3;home;wait 2.5" }
$cc = ';swipe 340 2 340 400 200;wait 2;home;wait 2;swipe 180 2 180 500 200;wait 2;home;wait 2' * 3
$steps = 'wait 100;home;wait 90;key 1;home;wait 8' + $apps + $apps + ';wait 14' + $cc + ';wait 14' + $apps + ';wait 14'
for ($k=1; $k -le $N; $k++) { $nm="$Name$k"
  & "$W\i17-test.ps1" -Img $Img -Name $nm -NoWait -MySteps $steps 2>$null | Select-Object -Last 2
  if ($LASTEXITCODE) { "STOP: $nm 启动被拒或失败 $LASTEXITCODE"; exit 2 }
  & "$W\ctl-run.ps1" -Name "${nm}End" -Attach -Ios -Timeout 40 -Steps 'wait 1' 2>$null | Select-Object -Last 1
  $back=$false; for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { $back=$true; break }; Start-Sleep 5 }
  if (-not $back) { "STOP: $nm 15 分钟没回 fastboot"; exit 3 }
  "$(Get-Date -Format HH:mm:ss) $nm done"; Start-Sleep 20 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【释放手机：$Name 跑完】**`n"); 'REP DONE'
