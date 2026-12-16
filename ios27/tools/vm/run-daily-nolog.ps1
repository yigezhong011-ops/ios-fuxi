# 12-11 Claude：流畅度对照版——关掉 fuxi-logdump（dj=），模拟触控推迟到开机 240 s，去掉 wifi-aj=1 省参数。
# 合并日常镜像全自动测试（Claude 2026-12-10 晚，用户出门时要求）：一个镜像里同时有
#   流畅度（stage8-unified）、Apple ID 注入 + fuxi-fpengine（本地 APPLEID=1 编）、基带 fuxi-modem=15、Wi-Fi 自动加入 wifi-aj=1。
# 全自动：afb（fuxi-auto-fb 等长改名）+ 看门狗（内核默认开，90 s 开机期限）+ 串口全程录；模拟触控开关应用模式 ts=1120
#   （fuxi-tsim 等长改名为 ts，120 s 后点 dock 应用、上滑关闭，测首帧/停稳/最长停顿）。没回 fastboot 就报 ALERT。
# Apple ID 注入保持开（不改名 fuxi-no-appleid-fix）。参数不够先去 bluetooth=1。
param([Parameter(Mandatory)][string]$Image, [Parameter(Mandatory)][string]$Name, [string[]]$Extra = @(), [int]$AutoFb = 330, [int[]]$ShotAt = @())
$ErrorActionPreference = 'Stop'
$dir = 'E:\DSH-Fuxi\ios27\stage8-unified-daily'; New-Item -ItemType Directory -Force $dir | Out-Null
$imgName = "boot-daily-$Name.img"
$src = '/mnt/' + ($Image.Substring(0,1).ToLower()) + ($Image.Substring(2) -replace '\\','/')
$extraArgs = @('fuxi-modem=15', "afb=$AutoFb", 'ts=1120', 'dj=org.unixnu.fuxi.logdump', 'omgl=1') + $Extra
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', "local:$src", '--out-dir', '/mnt/e/DSH-Fuxi/ios27/stage8-unified-daily',
    '--out-name', $imgName, '--tmp-tag', "daily-$Name", '--extra-args') + $extraArgs + @('--adt-udid2') + @('--drop-args', 'bluetooth=1', 'wifi-aj=1', 'offline-mobile-graphics-load=1')
$prep = wsl -e python3 @argv 2>&1
if (-not ($prep -match '6-POINT CHECK: PASS')) { $prep | Select-Object -Last 5; throw "prep failed: $Name" }
$prep | Select-String 'boot-args' | Select-Object -Last 1
wsl -e python3 -I /mnt/e/DSH-Fuxi/ios27/claude/patch-argname.py "/mnt/e/DSH-Fuxi/ios27/stage8-unified-daily/$imgName" 'fuxi-tsim=ts' 'fuxi-auto-fb=afb' 'disable-jobs=dj' 'offline-mobile-graphics-load=omgl'
if ($LASTEXITCODE) { throw "argname patch failed: $Name" }
$fb = & 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe' devices
if (-not ($fb -match 'fastboot')) { throw "phone not in fastboot, not testing $Name" }
$log = "$dir\daily-$Name-$(Get-Date -Format HHmmss)-com.log"
$r = & 'E:\DSH-Fuxi\ios27\claude\test-boot.ps1' -BootImage "$dir\$imgName" -LogPath $log -CaptureSeconds ($AutoFb + 20) -ReturnSeconds 120 -ShotAt $ShotAt
$ok = ($r -join "`n") -match 'RESULT OK'
function Get-Count($p) { (Select-String -Path $log -Pattern $p | Measure-Object).Count }
$sb = (Select-String -Path $log -Pattern '\[fuxi-ui\] SpringBoard\[\d+\] fp=(\d+)MB' | Select-Object -Last 1)
$fp = if ($sb) { $sb.Matches[0].Groups[1].Value } else { '?' }
$last = (Select-String -Path $log -Pattern 'snap-io t=(\d+)s' | Select-Object -Last 1)
$t = if ($last) { $last.Matches[0].Groups[1].Value } else { '?' }
$apps = @(foreach ($x in (Select-String -Path $log -Pattern '\[fuxi-tsim\] app \d+ slot \d gap-before (\d+) ms: first flip (\d+) ms, settled (\d+) ms(?:.*?longest pause (\d+) ms)?')) {
    $m = $x.Matches[0].Groups; [pscustomobject]@{first=[int]$m[2].Value; settled=[int]$m[3].Value; pause=$(if($m[4].Success){[int]$m[4].Value}else{0})} })
$appSum = if ($apps.Count) { "开关应用 $($apps.Count) 次 首帧均 $([math]::Round(($apps | Measure-Object first -Average).Average)) ms 停稳均 $([math]::Round(($apps | Measure-Object settled -Average).Average)) ms 最长停顿 $(($apps | Measure-Object pause -Maximum).Maximum) ms 卡顿>100ms $(@($apps | Where-Object pause -gt 100).Count) 次" } else { '开关应用 0 次' }
$radio = (Select-String -Path $log -Pattern 'FuxiRadio: .*' | Select-Object -First 2 | ForEach-Object { $_.Matches[0].Value }) -join ' ; '
$wifi = Get-Count 'wifi.*(associated|linkup|link up|DHCP|ip address)'
$crash = Get-Count '(EXC_|SIGABRT|SIGSEGV|SIGTRAP|crashed|ReportCrash|panic\()'
$line = "$(Get-Date -Format 'MM-dd HH:mm') daily-$Name：$appSum；SpringBoard ${fp}MB，串口到 t=${t}s，注入行 $(Get-Count '\[fuxi-appleid-inject\]')，fpengine 行 $(Get-Count 'fpengine')，Wi-Fi 行 $wifi，崩溃类行 $crash，基带 [$radio]，回 fastboot $(if($ok){'OK'}else{'ALERT'}) | $(Split-Path $log -Leaf)"
Add-Content -Path 'E:\DSH-Fuxi\ios27\claude\daily-results.txt' -Encoding utf8 -Value $line
$line
if (-not $ok) { 'RESULT ALERT'; exit 2 }
'RESULT OK'
