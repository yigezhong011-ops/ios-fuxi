# i17-sms.ps1 : 对比四轮跑完后，用 bb10 临时启动一次，留出约 6 分钟等用户发短信，然后回 fastboot
$bd='E:\DSH-Fuxi\AGENT_BOARD.md'; $fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'
$ok=$false; for ($i=0; $i -lt 300; $i++) { if (((Get-Content -LiteralPath $bd -Encoding UTF8 -Tail 60) -match '^\*\*Claude.*释放手机：bb10 / bb9') -and ((& $fb devices) -match 'fastboot')) { $ok=$true; break }; Start-Sleep 5 }
if (-not $ok) { 'STOP: 对比没有正常结束'; exit 1 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【占用手机：收短信测试，约 9 分钟】**`n")
& "$W\i17-test.ps1" -Img E:\DSH-Fuxi\bb17\bb17b10-nm17h-8g-auto10.img -Name sms1 -NoWait -MySteps 'wait 60;home;wait 120;home;wait 120;home;wait 90'
if ($LASTEXITCODE) { "STOP: 启动失败 $LASTEXITCODE"; exit 2 }
& "$W\ctl-run.ps1" -Name sms1End -Attach -Ios -Timeout 40 -Steps 'wait 1' | Select-Object -Last 1
$b=$false; for ($i=0; $i -lt 180; $i++) { if ((& $fb devices) -match 'fastboot') { $b=$true; break }; Start-Sleep 5 }
if (-not $b) { 'STOP: 15 分钟没回 fastboot'; exit 3 }
[IO.File]::AppendAllText($bd, "`n**Claude 12-17 $(Get-Date -Format HH:mm)【释放手机：收短信测试完】**`n"); 'SMS DONE'
