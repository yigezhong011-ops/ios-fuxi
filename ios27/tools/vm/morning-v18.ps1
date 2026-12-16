# 早上一键测试（Claude 2026-12-09 晚写）：用户开机、运行它、把手机切到 fastboot 插 USB，就可以走。
# 1. 查 v18（package run 48316738820）是否编译成功；没成功就记一笔退出，不上机。
# 2. 等手机进 fastboot（最多 30 分钟）。
# 3. 跑 run-v18-night.ps1 三轮（都带看门狗 + 自动回 fastboot + 模拟触控；任一轮没回 fastboot 立即停）。
# 结果：E:\DSH-Fuxi\ios27\claude\night-v18.txt
$ErrorActionPreference = 'Stop'
$sum = 'E:\DSH-Fuxi\ios27\claude\night-v18.txt'
$run = '48316738820'
function Write-Note($t) { $l = "$(Get-Date -Format 'MM-dd HH:mm') $t"; Add-Content -Path $sum -Encoding utf8 -Value $l; Write-Host $l }
Write-Note '早上测试开始'
$tok = ((Get-Content 'E:\DSH-Fuxi\token2.txt' -Raw -Encoding utf8) -replace "^\uFEFF", '').Trim()
$h = @{ Authorization = "Bearer $tok"; 'User-Agent' = 'generic-client'; Accept = 'application/vnd.github+json' }
$r = Invoke-RestMethod -Headers $h "https://api.github.com/repos/yigezhong011-ops/unixnu-fuxi/actions/runs/$run"
if ($r.status -ne 'completed' -or $r.conclusion -ne 'success') { Write-Note "v18 没编成（$($r.status) $($r.conclusion)），不上机，等 Claude 处理"; Read-Host '按回车关闭'; exit 1 }
Write-Note 'v18 编译成功，等手机进 fastboot（最多 30 分钟）'
$fbExe = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$deadline = (Get-Date).AddMinutes(30)
while (-not ((& $fbExe devices) -match 'fastboot')) {
    if ((Get-Date) -gt $deadline) { Write-Note '30 分钟内没看到 fastboot，不测了'; exit 1 }
    Start-Sleep 10
}
Write-Note '手机在 fastboot，开始三轮测试（约 20 分钟），电脑请保持开机'
& 'E:\DSH-Fuxi\ios27\claude\run-v18-night.ps1' -RunId $run
Write-Note '早上测试结束（手机应停在 fastboot）'
