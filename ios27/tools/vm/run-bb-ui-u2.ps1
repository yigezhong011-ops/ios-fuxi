# 基带镜像能否进桌面（Claude 2026-12-09）：fuxi-modem=15 + 模拟触控 + auto-fb，全自动，测完自动回 fastboot。
# 启动参数只有 994 字节，用等长改写内核里的参数名腾空间：
#   fuxi-no-appleid-fix -> smp（读到 smp=1，关 Apple ID 注入，省 22 字节）
#   fuxi-tsim -> vsync（读到 120，触摸循环启动 120 s 后模拟解锁+翻页 90 s）
#   -KeepAppleID（12-11）：不改名 smp，Apple ID 注入保持开（基带 Fake Boot 靠注入进 CommCenter）
#   -NoCC：disable-jobs -> dj，加 dj=com.apple.CommCenter（关掉 CommCenter）
param([Parameter(Mandatory)][string]$RunId, [Parameter(Mandatory)][string]$Tag, [Parameter(Mandatory)][string]$Name,
      [switch]$NoCC, [string[]]$Extra = @(), [int]$AutoFb = 250, [string[]]$Rename = @(), [switch]$Bbfw, [string]$BbfwDir = 'Mav25-trunc', [switch]$KeepWifi, [switch]$Apps, [switch]$AppStore, [switch]$ShortAutoFb, [switch]$KeepAppleID, [int[]]$ShotAt = @(), [string[]]$Drop = @(), [string[]]$AddonRemove = @(), [switch]$NoTsim, [string]$Ts = '1120', [string]$LogdumpList = '/mnt/e/DSH-Fuxi/ios27/claude/logdump-processes-baseband.txt')
$ErrorActionPreference = 'Stop'
$dir = "E:\DSH-Fuxi\ios27\stage8-unified-$Tag"; New-Item -ItemType Directory -Force $dir | Out-Null
$imgName = "boot-$Tag-bb-$Name.img"
# 12-10：-ShortAutoFb 把内核里的 fuxi-auto-fb 等长改名为 afb（省 9 字节给对比参数）；改名失败会在启动前报错，不会上机
if ($ShortAutoFb) { $Rename += 'fuxi-auto-fb=afb' }
$extraArgs = @('fuxi-modem=15', $(if ($ShortAutoFb) { "afb=$AutoFb" } else { "fuxi-auto-fb=$AutoFb" })) + $(if ($Apps) { @("ts=$Ts") } elseif ($AppStore) { @('ts=2120') } else { @() }) + $(if ($NoCC) { @('dj=com.apple.CommCenter') } else { @() }) + $Extra
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag",
    '--out-name', $imgName, '--tmp-tag', "$Tag-bb-$Name", '--extra-args') + $extraArgs + @('--drop-args', 'bluetooth=1') + $(if ($KeepWifi) { @() } else { @('wifi-aj=1') }) + $Drop
# -Bbfw：Mav25 固件（苹果二进制，只在本地镜像里）挂到 /usr/standalone/firmware，外加 logdump 抓基带进程
if ($AddonRemove) { $argv += @('--addon-remove') + $AddonRemove }   # 12-12: drop gpuaddon entries (libCoreFP.so filled the FAT)
$argv += @('--adt-udid2')   # 12-11 Claude: ADT /product udid-version=2 (MobileGestalt UDID without waiting for IMEI)
$argv += @('--addon-file', "etc/logdump/processes.txt=$LogdumpList"); if ($Bbfw) { foreach ($f in Get-ChildItem "E:\DSH-Fuxi\fw-mav25\$BbfwDir" -File) { $argv += "baseband-fw/standalone/Baseband/Mav25/$($f.Name)=/mnt/e/DSH-Fuxi/fw-mav25/$BbfwDir/$($f.Name)" } }
$ErrorActionPreference = 'Continue'; $prep = wsl -e python3 @argv 2>&1; $ErrorActionPreference = 'Stop'
if (-not ($prep -match '6-POINT CHECK: PASS')) { $prep | Select-Object -Last 5; throw "prep failed: $Name" }
$pairs = @($(if (-not $KeepAppleID) { 'fuxi-no-appleid-fix=smp' }), $(if ($NoTsim) { 'fuxi-tsim=nots' } elseif ($Apps -or $AppStore) { 'fuxi-tsim=ts' } else { 'fuxi-tsim=vsync' })) + $(if ($NoCC) { @('disable-jobs=dj') } else { @() }) + $Rename | Where-Object { $_ }
wsl -e python3 -I /mnt/e/DSH-Fuxi/ios27/claude/patch-argname.py "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag/$imgName" @pairs
if ($LASTEXITCODE) { throw "argname patch failed: $Name" }
$fb = & 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe' devices
if (-not ($fb -match 'fastboot')) { throw "phone not in fastboot, not testing $Name" }
$log = "$dir\bb-$Name-$(Get-Date -Format HHmmss)-com.log"
$r = & 'E:\DSH-Fuxi\ios27\claude\test-boot.ps1' -BootImage "$dir\$imgName" -LogPath $log -CaptureSeconds ($AutoFb + 20) -ReturnSeconds 120 -ShotAt $ShotAt
$ok = ($r -join "`n") -match 'RESULT OK'
$sb = (Select-String -Path $log -Pattern '\[fuxi-ui\] SpringBoard\[\d+\] fp=(\d+)MB' | Select-Object -Last 1)
$fp = if ($sb) { $sb.Matches[0].Groups[1].Value } else { '?' }
$last = (Select-String -Path $log -Pattern 'snap-io t=(\d+)s' | Select-Object -Last 1)
$t = if ($last) { $last.Matches[0].Groups[1].Value } else { '?' }
$flips = (Select-String -Path $log -Pattern 'dpu flips=(\d+)' | Select-Object -Last 1)
$fl = if ($flips) { $flips.Matches[0].Groups[1].Value } else { '?' }
$tsim = [bool](Select-String -Path $log -Pattern '\[fuxi-tsim\] done' -Quiet)
$cc = (Select-String -Path $log -Pattern 'CommCenter' | Measure-Object).Count
# -Apps：开关应用模式（fuxi-tsim=1000+120 改写成 ts=1120），每次点击一行 [fuxi-tsim] app …
$appRows = foreach ($x in (Select-String -Path $log -Pattern '\[fuxi-tsim\] app \d+ slot \d gap-before (\d+) ms: first flip (\d+) ms, settled (\d+) ms(?:.*?prev close moved until (\d+) ms \(moving at tap (\d)\), press flips (\d+), longest pause (\d+) ms at (\d+) ms)?')) {
    $m = $x.Matches[0].Groups
    [pscustomobject]@{gap=[int]$m[1].Value; first=[int]$m[2].Value; settled=[int]$m[3].Value; v19=$m[4].Success
        close=$(if($m[4].Success){[int]$m[4].Value}else{0}); moving=$(if($m[5].Success){[int]$m[5].Value}else{0})
        pause=$(if($m[7].Success){[int]$m[7].Value}else{0}); pauseAt=$(if($m[8].Success){[int]$m[8].Value}else{0})} }
$appSum = ''
foreach ($g in 350,1500) { $rows = @($appRows | Where-Object gap -eq $g); if ($rows.Count) {
    $appSum += "，间隔 ${g}ms：$($rows.Count) 次 首帧均 $([math]::Round(($rows | Measure-Object first -Average).Average)) ms 停稳均 $([math]::Round(($rows | Measure-Object settled -Average).Average)) ms 最慢 $(($rows | Measure-Object settled -Maximum).Maximum) ms"
    # 12-10 v19 起：上一次关闭动画停在滑后多少 ms、点击时关闭动画还在动的次数、打开过程中最长停顿（> 100 ms 算卡顿）
    $n = @($rows | Where-Object v19)
    if ($n.Count) { $worst = $n | Sort-Object pause -Descending | Select-Object -First 1
        $appSum += " 关闭动画均停在 $([math]::Round(($n | Measure-Object close -Average).Average)) ms、点击时仍在动 $(@($n | Where-Object moving -eq 1).Count) 次 最长停顿 $($worst.pause) ms（在 $($worst.pauseAt) ms）卡顿>100ms $(@($n | Where-Object pause -gt 100).Count) 次" } } }
$line = "$(Get-Date -Format 'MM-dd HH:mm') $Tag bb-$Name$appSum：SpringBoard ${fp}MB，串口到 t=${t}s，翻页 $fl，模拟触控 $(if($tsim){'完成'}else{'无'})，CommCenter 行 $cc，回 fastboot $(if($ok){'OK'}else{'ALERT'}) | $(Split-Path $log -Leaf)"
Add-Content -Path 'E:\DSH-Fuxi\ios27\claude\bb-results.txt' -Encoding utf8 -Value $line
$line
# 12-16 声音检查（用户：不要再把声音弄丢了）：4711a76-nm18 用户确认有声音时的特征。触感就绪服务已发布、声音驱动已加载、有写入、没有映射失败、
# 音频服务没有崩溃、功放正常。新镜像出现 SOUND ALERT 就不能给用户用，也不能合并。旧镜像没有这一行，只报 UNKNOWN。
$svc = (Select-String -Path $log -Pattern 'fuxi audio svc: state (\d+) ahs (\d+) .*mapfail (\d+) \| hal loads (\d+) writes (\d+)' | Select-Object -Last 1)
$amp = [bool](Select-String -Path $log -Pattern 'fuxi audio: stage 60 .* amps 0x3 .* err 0 ' -Quiet)
$adx = (Select-String -Path $log -Pattern 'sheng-exit: audiomxd|AVHapticClient.*timed out|FailedToBecomeReadyForPlayback' | Measure-Object).Count
if (-not $svc) { $snd = 'SOUND UNKNOWN（没有声音服务的记录：旧镜像，或新代码丢了）' }
else { $g = $svc.Matches[0].Groups
    $good = $g[1].Value -eq '1' -and $g[2].Value -eq '1' -and $g[3].Value -eq '0' -and [int]$g[4].Value -ge 1 -and [int]$g[5].Value -gt 0 -and $amp -and $adx -eq 0
    $snd = "$(if ($good) {'SOUND OK'} else {'SOUND ALERT'})：服务 $($g[1].Value) 触感就绪 $($g[2].Value) 映射失败 $($g[3].Value) 驱动加载 $($g[4].Value) 写入 $($g[5].Value) 功放 $amp 故障 $adx" }
$snd
Add-Content -Path 'E:\DSH-Fuxi\ios27\claude\bb-results.txt' -Encoding utf8 -Value "    $snd"
if (-not $ok) { 'RESULT ALERT'; exit 2 }
'RESULT OK'
