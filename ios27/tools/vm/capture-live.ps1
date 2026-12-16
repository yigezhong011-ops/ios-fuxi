param([int]$Sec = 40, [string]$Out)
$n = Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB\\VID_1209&PID_316D%'" | ForEach-Object { if ($_.Name -match '\((COM\d+)\)') { $Matches[1] } } | Select-Object -First 1
if (-not $n) { 'no port'; exit 1 }
$sp = New-Object IO.Ports.SerialPort $n, 115200; $sp.ReadTimeout = 500; $sp.DtrEnable = $true; $sp.Open()
$fs = [IO.File]::Open($Out, 'Create', 'Write', 'ReadWrite'); $buf = New-Object byte[] 16384; $end = (Get-Date).AddSeconds($Sec)
while ((Get-Date) -lt $end) { try { $k = $sp.Read($buf, 0, $buf.Length); $fs.Write($buf, 0, $k); $fs.Flush() } catch [TimeoutException] { } }
$sp.Close(); $fs.Close(); "read $((Get-Item $Out).Length) bytes"
