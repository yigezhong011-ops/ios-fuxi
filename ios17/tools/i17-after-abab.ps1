# 等四轮对比结束（ALL DONE）才开始基带重启验证；对比中途停了就不接着跑
param([string]$Out)
for ($i=0; $i -lt 720; $i++) { $t=Get-Content -LiteralPath $Out -Raw; if ($t -match 'ALL DONE') { break }; if ($t -match '(?m)^STOP') { 'STOP: 对比中途停了'; exit 1 }; Start-Sleep 5 }
if ($t -notmatch 'ALL DONE') { 'STOP: 等太久'; exit 1 }
Start-Sleep 20
& E:\DSH-Fuxi\dump\wsl\i17-boots.ps1 -Img E:\DSH-Fuxi\bb17\bb17b12-nm17h-8g-auto10.img -N 12 -Tag b12m -Steps 'wait 170' -Stop 3
