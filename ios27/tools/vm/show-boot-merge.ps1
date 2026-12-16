# 12-16 Claude: start showMerge (temporary boot) and watch the cable for 3.5 minutes. Read-only after the start.
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $D = 'E:\DSH-Fuxi\ios27\stage8-unified-daily'
if (-not ((& $fb devices) -match 'fastboot')) { 'STOP: not in fastboot'; exit 4 }
$ErrorActionPreference = 'Continue'
& $fb boot "$D\boot-daily-bb-showMerge.img" 2>&1 | Select-Object -Last 2 | ForEach-Object { "$_" }
$log = "$D\showMerge-com.log"; $sw = New-Object IO.StreamWriter($log, $false); $end = (Get-Date).AddSeconds(210); $sp = $null; $buf = New-Object byte[] 16384
while ((Get-Date) -lt $end) {
    if (-not $sp) {
        $n = Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB\\VID_1209&PID_316D%'" -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Name -match '\((COM\d+)\)') { $Matches[1] } } | Select-Object -First 1
        if ($n) { try { $sp = New-Object IO.Ports.SerialPort $n, 115200; $sp.ReadTimeout = 500; $sp.DtrEnable = $true; $sp.Open() } catch { $sp = $null } }
        if (-not $sp) { Start-Sleep 1; continue }
    }
    try { $k = $sp.Read($buf, 0, $buf.Length); $sw.Write([Text.Encoding]::ASCII.GetString($buf, 0, $k)) } catch [TimeoutException] { } catch { try { $sp.Close() } catch { }; $sp = $null }
}
if ($sp) { $sp.Close() }; $sw.Close()
$crash = @(Select-String -Path $log -Pattern 'sheng-exit: (backboardd|SpringBoard)').Count
$panic = @(Select-String -Path $log -SimpleMatch -Pattern 'panic(cpu').Count
$size = (Get-Item $log).Length
"log $size bytes; crashes $crash; panics $panic"
Select-String -Path $log -Pattern '\[fuxi-ui\] SpringBoard|snap-io t=|fuxi-battery' | Select-Object -Last 3 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(170, $_.Line.Length)) }
if ((& $fb devices) -match 'fastboot') { 'phone is in fastboot' } else { 'phone is running' }
'DONE'
