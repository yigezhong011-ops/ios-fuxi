# 实时监听本地 CI（Mac 虚拟机里的 ~/ci/03-build.sh）。Claude 2026-12-10。
# 用法：powershell -File E:\DSH-Fuxi\ios27\vm\watch-ci.ps1 [-Log build-6.log] [-Every 10]
#   不给 -Log 就跟最新的 ~/ci/logs/build-*.log。每 Every 秒刷新：当前步骤、各步耗时、最后一行输出。
#   编完（BUILD DONE）或出错（unixnu: ... failed / error:）时响铃并停。Ctrl+C 退出，不影响编译。
param([string]$Log = '', [int]$Every = 10)
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$ssh = @('-i', 'E:\DSH-Fuxi\keys\macvm_ed25519', '-o', 'BatchMode=yes', '-o', 'UserKnownHostsFile=E:\DSH-Fuxi\keys\known_hosts',
         '-o', 'ConnectTimeout=10', '-p', '2222', 'zhong@127.0.0.1')
$stepName = @{
    'checkout' = '拉代码'; 'fetch and trust bundle' = '取 iOS 文件和信任表'; 'pin ath12k freebsd sources' = 'FreeBSD 源码';
    'gpu addon and owner trust' = 'GPU 附加模块'; 'root policies' = '系统策略'; 'data seed' = '数据盘种子';
    'package' = '打包（UEFI + 内核 + 镜像）'; 'collect' = '收集输出'; 'platform seed + zap firmware' = '芯片种子 + GPU 固件'; 'baseband ADT node' = '基带设备树 + Adreno740 修改'
}
function Get-StepCn([string]$s) { foreach ($k in $stepName.Keys) { if ($s -like "$k*") { return $stepName[$k] } }; $s }
if (-not $Log) { $Log = (& ssh @ssh 'ls -t ~/ci/logs/build-*.log | head -1 | xargs basename').Trim() }
Write-Host "监听 ~/ci/logs/$Log（每 $Every 秒；Ctrl+C 退出）" -ForegroundColor Cyan
$lastKey = ''
while ($true) {
    # 一次 ssh 拿全部：虚拟机时间、编译进程在不在、步骤行、最后一行、错误行
    $remote = "date +%H:%M:%S; pgrep -f 03-build.sh >/dev/null && echo RUN || echo STOP; " +
              "grep '^=====' ~/ci/logs/$Log; echo '@@'; grep -v '^\s*$' ~/ci/logs/$Log | tail -1 | cut -c1-150; echo '@@'; " +
              "grep -E 'BUILD DONE|unixnu: .*failed|^error:| error: |Traceback' ~/ci/logs/$Log | tail -3 | cut -c1-200"
    $out = & ssh @ssh $remote 2>$null
    if (-not $out) { Write-Host "$(Get-Date -Format HH:mm:ss) 连不上虚拟机，稍后重试" -ForegroundColor Yellow; Start-Sleep $Every; continue }
    $now = $out[0]; $state = $out[1]
    $sep = @(); for ($i = 0; $i -lt $out.Count; $i++) { if ($out[$i] -eq '@@') { $sep += $i } }
    $steps = @($out[2..($sep[0] - 1)] | Where-Object { $_ -match '^=====' })
    $last = if ($sep[1] - $sep[0] -gt 1) { $out[$sep[0] + 1] } else { '' }
    $errs = @($out | Select-Object -Skip ($sep[1] + 1))
    # 各步耗时（虚拟机时钟）
    $rows = @(); for ($i = 0; $i -lt $steps.Count; $i++) {
        $m = [regex]::Match($steps[$i], '^===== (\d\d:\d\d:\d\d) (.*)$'); $t = [datetime]::ParseExact($m.Groups[1].Value, 'HH:mm:ss', $null)
        $end = if ($i + 1 -lt $steps.Count) { [datetime]::ParseExact(([regex]::Match($steps[$i + 1], '\d\d:\d\d:\d\d')).Value, 'HH:mm:ss', $null) } else { [datetime]::ParseExact($now, 'HH:mm:ss', $null) }
        $d = $end - $t; if ($d.TotalSeconds -lt 0) { $d = $d.Add([timespan]::FromDays(1)) }
        $rows += [pscustomobject]@{ 开始 = $m.Groups[1].Value; 步骤 = (Get-StepCn $m.Groups[2].Value); 用时 = ('{0}分{1:00}秒' -f [int][math]::Floor($d.TotalMinutes), $d.Seconds) }
    }
    $key = "$($steps.Count)|$state|$($errs -join '|')"
    if ($key -ne $lastKey) {
        Clear-Host
        Write-Host "本地 CI  $Log   虚拟机时间 $now   $(if ($state -eq 'RUN') { '编译中' } else { '已停止' })" -ForegroundColor Cyan
        $rows | Format-Table -AutoSize | Out-String | Write-Host
        $lastKey = $key
    }
    Write-Host ("`r{0} {1,-150}" -f $now, $last) -NoNewline
    $done = $errs | Where-Object { $_ -match 'BUILD DONE' }
    $fail = $errs | Where-Object { $_ -notmatch 'BUILD DONE' }
    if ($state -eq 'STOP') {
        Write-Host ''
        if ($done) { Write-Host "编完了：$done   镜像在虚拟机 ~/ci/out/<提交号>/，拷到 E:\DSH-Fuxi\ios27\vm-out\" -ForegroundColor Green }
        else { Write-Host '编译停了，没看到 BUILD DONE。最后的错误行：' -ForegroundColor Red; $fail | ForEach-Object { Write-Host "  $_" -ForegroundColor Red } }
        [Console]::Beep(880, 300); [Console]::Beep(660, 300)
        break
    }
    Start-Sleep $Every
}
