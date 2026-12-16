# 盯一个 GitHub Actions run：每 3 分钟查一次，遇到下面情况立即退出（后台运行，退出即通知）。不打印令牌。
#  - run 结束（成功/失败/取消）
#  - 任何一步失败（job 还没结束也算）
#  - 排队超过 QueueMinutes 分钟没拿到构建机
#  - 同一步卡住超过 StepMinutes 分钟
param([Parameter(Mandatory)][string]$RunId, [string]$Repo = 'yigezhong011-ops/unixnu-fuxi',
      [int]$MaxMinutes = 420, [int]$QueueMinutes = 25, [int]$StepMinutes = 75)
$tok = ((Get-Content 'E:\DSH-Fuxi\token2.txt' -Raw -Encoding utf8) -replace "^\uFEFF", '').Trim()
$h = @{ Authorization = "Bearer $tok"; 'User-Agent' = 'generic-client'; Accept = 'application/vnd.github+json' }
$deadline = (Get-Date).AddMinutes($MaxMinutes)
$lastStep = ''; $stepSince = Get-Date; $queuedSince = $null
while ((Get-Date) -lt $deadline) {
    try {
        $r = Invoke-RestMethod -Headers $h "https://api.github.com/repos/$Repo/actions/runs/$RunId"
        $j = Invoke-RestMethod -Headers $h "https://api.github.com/repos/$Repo/actions/runs/$RunId/jobs"
    } catch { "[$(Get-Date -Format HH:mm)] 查询失败：$($_.Exception.Message)"; Start-Sleep 60; continue }
    $now = Get-Date -Format HH:mm
    if ($r.status -eq 'completed') {
        "RUN $RunId 结论=$($r.conclusion) 结束=$($r.updated_at)"
        foreach ($job in $j.jobs) {
            "job $($job.id) $($job.conclusion) 步骤数=$(@($job.steps).Count)"
            $job.steps | Where-Object { $_.conclusion -and $_.conclusion -notin 'success', 'skipped' } | ForEach-Object { "  失败步骤 #$($_.number) $($_.name) = $($_.conclusion)" }
        }
        exit 0
    }
    $job = $j.jobs | Select-Object -First 1
    $bad = @($job.steps | Where-Object { $_.conclusion -eq 'failure' })
    if ($bad.Count) { "[$now] 步骤失败（job 未结束）：" + (($bad | ForEach-Object { "#$($_.number) $($_.name)" }) -join '; '); exit 1 }
    if (-not $job -or $job.status -eq 'queued') {
        if (-not $queuedSince) { $queuedSince = Get-Date }
        if (((Get-Date) - $queuedSince).TotalMinutes -ge $QueueMinutes) { "[$now] 排队超过 $QueueMinutes 分钟仍没拿到构建机"; exit 2 }
    } else {
        $queuedSince = $null
        $cur = $job.steps | Where-Object { $_.status -eq 'in_progress' } | Select-Object -First 1
        $key = if ($cur) { "#$($cur.number) $($cur.name)" } else { 'none' }
        if ($key -ne $lastStep) { $lastStep = $key; $stepSince = Get-Date; "[$now] 进行中：$key" }
        elseif (((Get-Date) - $stepSince).TotalMinutes -ge $StepMinutes) { "[$now] $key 已卡 $StepMinutes 分钟"; exit 3 }
    }
    Start-Sleep 180
}
"TIMEOUT: run $RunId 未在 $MaxMinutes 分钟内结束"
