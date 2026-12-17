# i17-night.ps1 : k5/k4 交替四轮 → nm17h 两轮 → k5 熄屏唤醒；任何一步失败就停，手机停在 fastboot
$W='E:\DSH-Fuxi\dump\wsl'; $I='E:\DSH-Fuxi\bb17\bb17b9-nm17'
& "$W\i17-abab.ps1" -A "${I}k4c-8g-auto10.img" -B "${I}k5-8g-auto10.img" -NA ntK4 -NB ntK5 -Now
if ($LASTEXITCODE) { "NIGHT STOP abab $LASTEXITCODE"; exit 1 }
& "$W\i17-rep.ps1" -Img "${I}h-8g-auto10.img" -Name ntH -N 2
if ($LASTEXITCODE) { "NIGHT STOP rep $LASTEXITCODE"; exit 2 }
Start-Sleep 30
& "$W\i17-wake.ps1" -Img "${I}k5-8g-auto10.img" -Name ntK5wake
if ($LASTEXITCODE) { "NIGHT STOP wake $LASTEXITCODE"; exit 3 }
[IO.File]::AppendAllText('E:\DSH-Fuxi\AGENT_BOARD.md', "`n**Claude $(Get-Date -Format 'MM-dd HH:mm')【释放手机：夜间对比全部跑完，手机在 fastboot】**`n")
'NIGHT DONE'