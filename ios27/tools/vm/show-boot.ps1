# 12-16 Claude: wait for the running test to end in fastboot, start showU5 and watch the cable for 3 minutes. Read-only after the start.
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $D = 'E:\DSH-Fuxi\ios27\stage8-unified-daily'
$until = (Get-Date).AddMinutes(12)
while ((Get-Date) -lt $until) { $r = Join-Path $D 'nm12Ua-runner.txt'; if ((Get-Content $r -Raw) -match 'RESULT (OK|ALERT)') { break }; Start-Sleep 5 }
if ((Get-Content $r -Raw) -notmatch 'RESULT OK') { 'STOP: nm12Ua did not end well, phone left as it is'; exit 3 }
Start-Sleep 25
if (-not ((& $fb devices) -match 'fastboot')) { 'STOP: not in fastboot'; exit 4 }
$ErrorActionPreference = 'Continue'
& $fb boot "$D\boot-daily-bb-showU5.img" 2>&1 | Select-Object -Last 2 | ForEach-Object { "$_" }
$log = "$D\showU5-com.log"; $sw = New-Object IO.StreamWriter($log, $false); $end = (Get-Date).AddSeconds(210); $sp = $null; $buf = New-Object byte[] 16384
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
