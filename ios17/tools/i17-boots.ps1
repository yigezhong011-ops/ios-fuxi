# i17-boots.ps1 -Img X -N 15 -Tag t : 连续短启动，统计基带崩溃率。每次等基带状态过 60 s 再回 fastboot
param([string]$Img,[int]$N=15,[string]$Tag='mb',[string]$Steps='wait 85',[int]$Stop=3)
$bd='E:\DSH-Fuxi\AGENT_BOARD.md'; $fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'
$ok=$false; for ($i=0; $i -lt 360; $i++) { if ((Test-Path -LiteralPath $Img) -and ((Get-Date)-(Get-Item -LiteralPath $Img).LastWriteTime).TotalSeconds -gt 40) { $ok=$true; break }; Start-Sleep 5 }
if (-not $ok) { 'STOP: 镜像没有出来'; exit 1 }
if (-not ((& $fb devices) -match 'fastboot')) { 'STOP: 手机不在 fastboot'; exit 1 }
& "$W\i17-test.ps1" -Img $Img -Name chk -Check; if ($LASTEXITCODE) { 'STOP: 安全检查没过'; exit 1 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【占用手机：$Tag 连续 $N 次短启动，数基带崩溃】**`n")
$crash=0; $done=0; $reg=0
foreach ($k in 1..$N) { $nm="$Tag$k"
  $null = & "$W\i17-test.ps1" -Img $Img -Name $nm -NoWait -MySteps $Steps
  if ($LASTEXITCODE) { "STOP: $nm 启动失败 $LASTEXITCODE"; exit 2 }
  $null = & "$W\ctl-run.ps1" -Name "${nm}End" -Attach -Ios -Timeout 40 -Steps 'wait 1'
  $b=$false; for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { $b=$true; break }; Start-Sleep 5 }
  if (-not $b) { "STOP: $nm 15 分钟没回 fastboot"; exit 3 }
  $f=(Get-ChildItem "E:\DSH-Fuxi\logs\com3-$nm-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
  $seen=[bool](Select-String -LiteralPath $f -Pattern "60 s: the modem's status" -Quiet); $c=[bool](Select-String -LiteralPath $f -Pattern 'fatal raised|fatal=1 detected|FUXI_SSR: restart [0-9]+ begins' -Quiet); $r=[bool](Select-String -LiteralPath $f -Pattern 'the radio is registered' -Quiet)
  $v=(Select-String -LiteralPath $f -Pattern 'the proxy vote .*' | Select-Object -First 1).Matches.Value
  $s=(Select-String -LiteralPath $f -Pattern "FUXI_SSR: (restart|CommCenter|the modem is ready).*" | ForEach-Object { $_.Matches.Value }) -join " ; "; $last=(Select-String -LiteralPath $f -Pattern "the radio is (registered|not registered)" | Select-Object -Last 1).Matches.Value
  if ($seen) { $done++ }; if ($c) { $crash++ }; if ($r) { $reg++ }
  "$(Get-Date -Format HH:mm:ss) $nm 过60s=$seen 崩溃=$c 注册=$r | $v | SSR: $s | 最后: $last | 累计 崩溃 $crash / $done"
  if ($crash -ge $Stop) { "EARLY: 已有足够的崩溃样本"; break }; Start-Sleep 5 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【释放手机：$Tag 跑完，崩溃 $crash / $done，注册 $reg】**`n"); "BOOTS DONE 崩溃 $crash / $done 注册 $reg"
