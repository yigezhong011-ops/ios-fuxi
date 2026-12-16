# 12-14：每 5 秒盯 AGENT_BOARD.md，有新内容就打印（带时间戳），用于避免和 Claude 抢手机/虚拟机。
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File watch-board-5s.ps1
param(
    [string]$Board = 'E:\DSH-Fuxi\AGENT_BOARD.md',
    [int]$Seconds = 5
)
$ErrorActionPreference = 'Continue'
if (-not (Test-Path $Board)) { "NO_BOARD: $Board"; exit 1 }

$fs = [System.IO.File]::Open($Board, 'Open', 'Read', 'ReadWrite')
$fs.Seek(0, 'End') | Out-Null
$last = $fs.Length
"WATCH START at $((Get-Date).ToString('HH:mm:ss')) (offset $last, every ${Seconds}s)"

while ($true) {
    Start-Sleep -Seconds $Seconds
    try {
        $len = (Get-Item $Board).Length
    } catch { continue }
    if ($len -eq $last) { continue }
    if ($len -lt $last) {   # 文件被重写/压缩
        $last = 0
    }
    $fs2 = [System.IO.File]::Open($Board, 'Open', 'Read', 'ReadWrite')
    $fs2.Seek($last, 'Begin') | Out-Null
    $buf = New-Object byte[] ($len - $last)
    $read = $fs2.Read($buf, 0, $buf.Length)
    $fs2.Close()
    $last = $len
    $text = [System.Text.Encoding]::UTF8.GetString($buf, 0, $read)
    $stamp = (Get-Date).ToString('HH:mm:ss')
    foreach ($line in ($text -split "`n")) {
        if ($line.Trim().Length -gt 0) { "[$stamp] $line" }
    }
}
