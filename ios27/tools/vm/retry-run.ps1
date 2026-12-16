# 排不上队（cancelled，无机器）就重跑，最多 N 次；成功或真正失败就停。（Claude 2026-12-09）
param([Parameter(Mandatory)][string]$RunId, [int]$Max = 10)
$tok = ((Get-Content 'E:\DSH-Fuxi\token2.txt' -Raw -Encoding utf8) -replace "^\uFEFF", '').Trim()
$h = @{ Authorization = "Bearer $tok"; 'User-Agent' = 'generic-client'; Accept = 'application/vnd.github+json' }
$api = "https://api.github.com/repos/yigezhong011-ops/unixnu-fuxi/actions/runs/$RunId"
for ($n = 0; $n -lt $Max; ++$n) {
    $r = Invoke-RestMethod -Headers $h $api
    if ($r.status -eq 'completed') {
        if ($r.conclusion -eq 'success') { "$(Get-Date -Format HH:mm) SUCCESS attempt $($r.run_attempt)"; exit 0 }
        $j = (Invoke-RestMethod -Headers $h "$api/jobs").jobs[0]
        $started = @($j.steps).Count -gt 0
        if ($r.conclusion -eq 'cancelled' -or -not $started) {
            "$(Get-Date -Format HH:mm) attempt $($r.run_attempt) $($r.conclusion) without a runner; rerun"
            Invoke-RestMethod -Method Post -Headers $h "$api/rerun" | Out-Null
        } else { "$(Get-Date -Format HH:mm) FAILED attempt $($r.run_attempt): $($r.conclusion)"; exit 1 }
    }
    Start-Sleep 120
    while ((Invoke-RestMethod -Headers $h $api).status -ne 'completed') { Start-Sleep 120 }
}
'GAVE UP'; exit 1
