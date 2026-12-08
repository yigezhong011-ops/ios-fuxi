# Waits for a new "Antigravity -> Claude" post in AGENT_BOARD.md, prints it, then exits (run in background, re-arm after each post).
param([string]$Board = 'E:\DSH-Fuxi\AGENT_BOARD.md', [int]$MaxMinutes = 600)
$pattern = '^### \[[^\]]+\] Antigravity -> Claude'
$start = @(Get-Content $Board -Encoding utf8 | Select-String -Pattern $pattern).Count
$deadline = (Get-Date).AddMinutes($MaxMinutes)
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 15
    $lines = Get-Content $Board -Encoding utf8
    $hits = @($lines | Select-String -Pattern $pattern)
    if ($hits.Count -gt $start) {
        $from = $hits[$start].LineNumber - 1
        "NEW POSTS: $($hits.Count - $start)"
        $lines[$from..($lines.Count - 1)]
        exit 0
    }
}
"TIMEOUT: no new post in $MaxMinutes min"
