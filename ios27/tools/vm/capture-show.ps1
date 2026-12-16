# 12-16 Claude: read-only serial capture while the user tries the phone; reconnects when the port goes away, stops at 60 MB or after -Min minutes
param([int]$Min = 90, [string]$Out)
$fs = [IO.File]::Open($Out, 'Create', 'Write', 'ReadWrite'); $buf = New-Object byte[] 16384; $end = (Get-Date).AddMinutes($Min); $sp = $null
$mark = { param($t) $b = [Text.Encoding]::ASCII.GetBytes("`n[pc $(Get-Date -Format HH:mm:ss)] $t`n"); $fs.Write($b, 0, $b.Length); $fs.Flush() }
$next = Get-Date
while ((Get-Date) -lt $end -and $fs.Length -lt 60MB) {
    if ((Get-Date) -ge $next) { & $mark 'clock'; $next = (Get-Date).AddSeconds(20) }
    if (-not $sp) {
        $n = Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB\\VID_1209&PID_316D%'" -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Name -match '\((COM\d+)\)') { $Matches[1] } } | Select-Object -First 1
        if ($n) { try { $sp = New-Object IO.Ports.SerialPort $n, 115200; $sp.ReadTimeout = 500; $sp.DtrEnable = $true; $sp.Open(); & $mark 'port open' } catch { $sp = $null } }
        if (-not $sp) { Start-Sleep 2; continue }
    }
    try { $k = $sp.Read($buf, 0, $buf.Length); $fs.Write($buf, 0, $k); $fs.Flush() } catch [TimeoutException] { } catch { & $mark 'port lost'; try { $sp.Close() } catch { }; $sp = $null }
}
if ($sp) { $sp.Close() }; "captured $($fs.Length) bytes"; $fs.Close()
