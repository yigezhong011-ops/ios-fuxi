# i17-sms2.ps1 : 收短信测试，基带崩溃就立即重启重来，最多 4 次；没崩就留约 6 分钟
$bd='E:\DSH-Fuxi\AGENT_BOARD.md'; $fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'
function Back { & "$W\ctl-run.ps1" -Name "smsEnd$(Get-Random -Maximum 9999)" -Attach -Ios -Timeout 40 -Steps 'wait 1' | Select-Object -Last 1
  for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { return $true }; Start-Sleep 5 }; return $false }
if (-not ((& $fb devices) -match 'fastboot')) { if (@(Back)[-1] -ne $true) { 'STOP: 没回 fastboot'; exit 3 } }
foreach ($k in 2..5) { $n="sms$k"
  & "$W\i17-test.ps1" -Img E:\DSH-Fuxi\bb17\bb17b10-nm17h-8g-auto10.img -Name $n -NoWait -MySteps 'wait 75;home' | Select-Object -Last 2
  if ($LASTEXITCODE) { "STOP: 启动失败 $LASTEXITCODE"; exit 2 }
  $f=(Get-ChildItem "E:\DSH-Fuxi\logs\com3-$n-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
  if (Select-String -LiteralPath $f -Pattern 'fatal raised' -Quiet) { "$n 基带崩溃，重来"; if (@(Back)[-1] -ne $true) { 'STOP: 没回 fastboot'; exit 3 }; Start-Sleep 5; continue }
  & "$W\ctl-run.ps1" -Name "${n}b" -Attach -Ios -NoReboot -Timeout 60 -Steps 'wait 110;home;wait 110;home;wait 100' | Select-Object -Last 2
  if (@(Back)[-1] -ne $true) { 'STOP: 没回 fastboot'; exit 3 }
  [IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【释放手机：收短信测试完】**`n"); "SMS DONE $n"; exit 0 }
'STOP: 连续 4 次都崩溃'; exit 4
