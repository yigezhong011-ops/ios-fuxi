# 12-12 Claude: 实时看测试日志（用户要求窗口一直开着）。自动跟随 stage8-unified-daily 里最新的 bb-*-com.log，
# 只显示关键行：模拟触控每次开应用、停顿、卡顿采样、崩溃、基带状态、温度、电量。Ctrl-C 退出。
$dir = 'E:\DSH-Fuxi\ios27\stage8-unified-daily'
$pat = '\[fuxi-tsim\]|\[fuxi-stall|fatal|panic|exited due to signal|crashed|ReportCrash\[|COACHZ baseband: \d+ s|FUXI_MODEM: the modem is|ipa-data|\[fuxi-thermal\]|\[fuxi-battery\]|\[fuxi-top\]|hwdt|watchdog'
$cur = $null
while ($true) {
    $f = Get-ChildItem $dir -Filter 'bb-*-com.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($f -and $f.FullName -ne $cur) {
        $cur = $f.FullName
        Write-Host "`n===== $(Get-Date -Format HH:mm:ss) 跟随 $($f.Name) =====" -ForegroundColor Cyan
        $job = Start-Job -ScriptBlock { param($p, $r) Get-Content $p -Wait -Tail 0 | Where-Object { $_ -match $r } } -ArgumentList $cur, $pat
    }
    if ($job) {
        foreach ($l in (Receive-Job $job)) {
            $c = if ($l -match 'fatal|panic|signal|crash|watchdog') { 'Red' } elseif ($l -match 'longest pause (\d+)' -and [int]$Matches[1] -gt 100) { 'Yellow' } else { 'Gray' }
            Write-Host $l -ForegroundColor $c
        }
    }
    $n = Get-ChildItem $dir -Filter 'bb-*-com.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($n -and $n.FullName -ne $cur -and $job) { Stop-Job $job; Remove-Job $job; $job = $null; $cur = $null }
    Start-Sleep -Milliseconds 500
}
