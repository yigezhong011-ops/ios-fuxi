# i17-abab.ps1 : 等留言板出现「释放手机」，再按 B A B A 同动作各跑两轮；任何一步异常就停
param([string]$A, [string]$B, [string]$NA, [string]$NB, [int]$AfterLine, [switch]$Now)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'; $bd='E:\DSH-Fuxi\AGENT_BOARD.md'
$ok=$false; for ($i=0; $i -lt 240; $i++) {
  $new = Get-Content -LiteralPath $bd -Encoding UTF8 | Select-Object -Skip $AfterLine
  if (($Now -or $new -match '^\*\*研究会话.*释放手机') -and ((& $fb devices) -match 'fastboot')) { $ok=$true; break }
  Start-Sleep 5 }
if (-not $ok) { 'STOP: 20 分钟内手机没有释放'; exit 1 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【占用手机：$NB 对 $NA，B A B A 四轮，约 35 分钟】**`n")
$apps = ''; foreach ($x in 55,138,222,305) { $apps += ";tap $x 735;wait 3;home;wait 2.5" }
$cc = ';swipe 340 2 340 400 200;wait 2;home;wait 2;swipe 180 2 180 500 200;wait 2;home;wait 2' * 3
$steps = 'wait 100;home;wait 90;key 1;home;wait 8' + $apps + $apps + ';wait 14' + $cc + ';wait 14' + $apps + ';wait 14'
foreach ($r in @(@($B,"${NB}1"),@($A,"${NA}1"),@($B,"${NB}2"),@($A,"${NA}2"))) {
  & "$W\i17-test.ps1" -Img $r[0] -Name $r[1] -NoWait -MySteps $steps | Select-Object -Last 3
  if ($LASTEXITCODE) { "STOP: $($r[1]) 启动被拒或失败 $LASTEXITCODE"; exit 2 }
  & "$W\ctl-run.ps1" -Name "$($r[1])End" -Attach -Ios -Timeout 40 -Steps 'wait 1' | Select-Object -Last 1
  $back=$false; for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { $back=$true; break }; Start-Sleep 5 }
  if (-not $back) { "STOP: $($r[1]) 15 分钟没回 fastboot"; exit 3 }
  "$(Get-Date -Format HH:mm:ss) $($r[1]) done"; Start-Sleep 45 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【释放手机：$NB / $NA 四轮跑完】**`n")
'ALL DONE'
