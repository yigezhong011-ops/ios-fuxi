# 流畅度全自动测量（Claude 2026-12-09）
# 镜像 = CI 内核（需含 8ff00e1）+ adsp=1（避开 ADSP 55 s 卡顿）+ 模拟触控（参数名改写成 vsync，触摸循环启动后 120 s 起 90 s）+ fuxi-auto-fb=250
# 只在手机已在 fastboot 时启动；测完必须自动回 fastboot，否则 RESULT ALERT，调用方应停止后续测试。
# 结果追加到 E:\DSH-Fuxi\ios27\claude\smooth-results.md
param([Parameter(Mandatory)][string]$RunId, [Parameter(Mandatory)][string]$Tag, [Parameter(Mandatory)][string]$Name,
      [string[]]$Extra = @(), [switch]$NoComfort, [int]$Comfort = -1, [int]$SimStart = 120, [switch]$ParseOnly, [string]$Log)
$ErrorActionPreference = 'Stop'
$dir = "E:\DSH-Fuxi\ios27\stage8-unified-$Tag"
New-Item -ItemType Directory -Force $dir | Out-Null
$img = "$dir\boot-$Tag-tsim-$Name.img"
if (-not $ParseOnly) {
    $argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag",
        '--out-name', "boot-$Tag-tsim-$Name.img", '--tmp-tag', "$Tag-tsim-$Name",
        '--extra-args', 'fuxi-no-appleid-fix=1', 'adsp=1', "fuxi-auto-fb=$($SimStart + 130)") + $(if ($NoComfort) { @('c=0') } elseif ($Comfort -ge 0) { @("c=$Comfort") } else { @() }) + $(if ($SimStart -ne 120) { @("ts=$SimStart") } else { @() }) + $Extra +
        @('--drop-args', 'bluetooth=1', 'wifi-aj=1')
    $prep = wsl -e python3 @argv 2>&1
    if (-not ($prep -match '6-POINT CHECK: PASS')) { $prep | Select-Object -Last 5; throw "prep failed: $Name" }
    # 内核里的参数名原地改写（等长，NUL 补齐），不占启动参数长度：
    #   fuxi-tsim -> vsync：读到 vsync=120，模拟触控在触摸循环启动后 120 s 开始
    #   -NoComfort：加参数 c=0，cpufreq-comfort -> c，读到 0，关掉手感降频
    $pairs = @($(if ($SimStart -ne 120) { "fuxi-tsim=ts" } else { "fuxi-tsim=vsync" }))
    if ($NoComfort -or $Comfort -ge 0) { $pairs += "cpufreq-comfort=c" }
    $py = "import sys`np=sys.argv[1]`nd=bytearray(open(p,'rb').read())`nfor pr in sys.argv[2:]:`n    o,n=pr.split('=')`n    o=o.encode()+b'\0'; n=n.encode().ljust(len(o),b'\0')`n    c=d.count(o)`n    assert c==1,(pr,c)`n    i=d.find(o); d[i:i+len(o)]=n; print('patched',pr,hex(i))`nopen(p,'wb').write(d)`n"
    [IO.File]::WriteAllText('E:\DSH-Fuxi\ios27\claude\patch-argname.py', $py, (New-Object Text.UTF8Encoding $false))
    $wimg = "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag/boot-$Tag-tsim-$Name.img"
    wsl -e python3 -I /mnt/e/DSH-Fuxi/ios27/claude/patch-argname.py $wimg @pairs
    if ($LASTEXITCODE) { throw "argname patch failed: $Name" }    $fb = & 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe' devices
    if (-not ($fb -match 'fastboot')) { throw "phone not in fastboot, not testing $Name" }
    $Log = "$dir\tsim-$Name-$(Get-Date -Format HHmmss)-com.log"
    $r = & 'E:\DSH-Fuxi\ios27\claude\test-boot.ps1' -BootImage $img -LogPath $Log -CaptureSeconds ($SimStart + 150) -ReturnSeconds 120
    $ok = ($r -join "`n") -match 'RESULT OK'
} else { $ok = $true }
$L = Get-Content $Log
$snap = foreach ($x in $L) { if ($x -match 'snap-io t=(\d+)s\].*dpu flips=(\d+) fence=(\d+)\(max=(\d+)us.*slow=(\d+)') { [pscustomobject]@{t=[int]$Matches[1]; flips=[int]$Matches[2]; max=[int]$Matches[4]; slow=[int]$Matches[5]} } }
$a = $snap | Where-Object { $_.t -le ($SimStart + 15) } | Select-Object -Last 1
$b = $snap | Where-Object { $_.t -ge ($SimStart + 95) -and $_.t -le ($SimStart + 125) } | Select-Object -First 1
$cpu = foreach ($x in $L) { if ($x -match '\[fuxi-cpufreq\] w\d+ d0=(\d+)MHz\((\d+)%\) d1=(\d+)MHz\((\d+)%\) d2=(\d+)MHz\((\d+)%\).*boosts=(\d+).*temp=(\d+)/(\d+)/(\d+)C') {
    [pscustomobject]@{d1=[int]$Matches[3]; b1=[int]$Matches[4]; d2=[int]$Matches[5]; b2=[int]$Matches[6]; boosts=[int]$Matches[7]; tmax=[int](@([int]$Matches[8],[int]$Matches[9],[int]$Matches[10]) | Measure-Object -Maximum).Maximum} } }
$tsim = ($L | Select-String '\[fuxi-tsim\] done' | Select-Object -First 1).Line
# cpufreq 窗口按出现顺序估算：取模拟触控开始后的行（boosts 开始增长之后）
$win = $cpu | Where-Object { $_.boosts -gt 0 }
if ($a -and $b) {
    $dt = $b.t - $a.t; $fps = [math]::Round(($b.flips - $a.flips) / $dt, 1); $slow = $b.slow - $a.slow; $maxf = $b.max
} else { $dt = 0; $fps = 'n/a'; $slow = 'n/a'; $maxf = 'n/a' }
$d1 = if ($win) { [math]::Round(($win | Measure-Object d1 -Average).Average) } else { 'n/a' }
$d2 = if ($win) { [math]::Round(($win | Measure-Object d2 -Average).Average) } else { 'n/a' }
$bz = if ($win) { [math]::Round((($win | Measure-Object b1 -Average).Average + ($win | Measure-Object b2 -Average).Average) / 2) } else { 'n/a' }
$tm = if ($cpu) { ($cpu | Measure-Object tmax -Maximum).Maximum } else { 'n/a' }
$bo = if ($cpu) { ($cpu | Select-Object -Last 1).boosts } else { 'n/a' }
$line = "| $(Get-Date -Format 'MM-dd HH:mm') | $Tag | $Name (起点 $SimStart s) | $($Extra -join ' ') | $fps | $slow | $maxf | $d1/$d2 | $bz% | $tm | $bo | $(if($tsim){'ok'}else{'无'}) | $(if($ok){'OK'}else{'ALERT'}) | $(Split-Path $Log -Leaf) |"
$res = 'E:\DSH-Fuxi\ios27\claude\smooth-results.md'
if (-not (Test-Path $res)) {
    Set-Content -Path $res -Encoding utf8 -Value @(
        '# 流畅度全自动测量结果（模拟触控 fuxi-tsim=100，窗口约 125→215 s）', '',
        '| 时间 | 内核 | 名称 | 额外参数 | 帧/秒 | 慢帧 | 最慢上屏 us | 大核/超大核 MHz | 大核占用 | 最高温 C | 升频次数 | 模拟触控 | 回 fastboot | 日志 |',
        '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |')
}
Add-Content -Path $res -Encoding utf8 -Value $line
$line
if (-not $ok) { Write-Output 'RESULT ALERT'; exit 2 }
Write-Output 'RESULT OK'
