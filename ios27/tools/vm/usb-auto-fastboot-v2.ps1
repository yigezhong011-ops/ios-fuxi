param(
    [Parameter(Mandatory=$true)][string]$BootImage,
    [string]$LogPath = "",
    [int]$CaptureSeconds = 80,
    # "auto": every present USB serial port of the SXNU control device (VID 1209 / PID 316D). The device's USB serial
    # string picks the Windows port: "QcomXnuUsbDebug" enumerates as COM4, "FuxiXnuUsbDebug" as COM3, so a hard-coded
    # COM4 cannot reach an image (for example the one on boot_b) that reports the other name.
    [string]$ComPort = "auto",
    [string]$Serial = "<fastboot-serial>",
    # 12-11: USB screenshots (usb-shot.inc.ps1) this many seconds after the port opens, saved next to the log
    [int[]]$ShotAt = @()
)
# v2 of E:\DSH-Fuxi\tools\usb-auto-fastboot.ps1 (2026-12-08, Claude). Same frames and fastboot steps; changes:
#  1. the control port is found by VID/PID instead of being fixed to COM4;
#  2. opening a port that another process still holds is retried for 10 s instead of failing at once;
#  3. if the phone is not in fastboot 35 s after REBOOT-FASTBOOT (the kernel fell back to a plain reset), the script
#     waits for the control port to come back and sends REBOOT-FASTBOOT once more;
#  4. when the phone is neither in fastboot nor showing a control port (still booting), it waits up to 60 s for one.

$ErrorActionPreference = 'Stop'
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'

function Get-Crc([string]$text) {
    [long]$crc = 4294967295
    foreach ($b in [Text.Encoding]::ASCII.GetBytes($text)) {
        $crc = $crc -bxor [long]$b
        for ($i = 0; $i -lt 8; $i++) {
            if ($crc -band 1) { $crc = ($crc -shr 1) -bxor 3988292384 } else { $crc = $crc -shr 1 }
        }
    }
    return ($crc -bxor 4294967295)
}

function New-SxnuFrame([string]$verb, [string]$session, [long]$seq) {
    $body = 'SXNU1 {0} {1:x8} {2}' -f $session, $seq, $verb
    return ('{0} {1:x8}' -f $body, (Get-Crc $body)) + "`n"
}

# Present COM ports of the SXNU control device, COM4 first.
function Get-SxnuPorts {
    if ($ComPort -ne 'auto') { return @($ComPort) }
    $ports = @()
    $devs = Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB\\VID_1209&PID_316D%'" -ErrorAction SilentlyContinue
    foreach ($d in $devs) { if ($d.Name -match '\((COM\d+)\)') { $ports += $Matches[1] } }
    return @($ports | Sort-Object -Descending -Unique)
}

function Wait-SxnuPorts([int]$seconds) {
    $until = (Get-Date).AddSeconds($seconds)
    do {
        $p = @(Get-SxnuPorts)
        if ($p.Count) { return $p }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $until)
    return @()
}

# 12-08: after ~50 min of a log flood the CDC-ACM function stops answering and Open() fails with ERROR_GEN_FAILURE
# ("A device attached to the system is not functioning", HRESULT 0x8007001F). Restarting the PnP device makes Windows
# re-enumerate it (new SET_CONFIGURATION / SET_LINE_CODING), which is what unplugging the cable did. Needs an elevated shell.
function Test-GenFailure($err) {
    $e = $err.Exception
    while ($e) {
        if ($e.HResult -eq -2147024865 -or $e.Message -match 'not functioning') { return $true }
        $e = $e.InnerException
    }
    return $false
}

function Reset-SxnuDevice([string]$portName) {
    $dev = Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'USB\\VID_1209&PID_316D%'" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "\($portName\)" } | Select-Object -First 1
    if (-not $dev) { Write-Output "[USB-AUTO] no PnP device behind $portName to restart"; return $false }
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) { Write-Output "[USB-AUTO] $portName is stuck (ERROR_GEN_FAILURE); restarting it needs an elevated PowerShell. Unplug/replug the cable instead."; return $false }
    $id = $dev.PNPDeviceID
    Write-Output "[USB-AUTO] $portName stuck (ERROR_GEN_FAILURE): pnputil /restart-device $id"
    $out = & pnputil.exe /restart-device "$id" 2>&1
    Write-Output "[USB-AUTO] pnputil: $(($out | Out-String).Trim())"
    $until = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $until) {
        Start-Sleep -Milliseconds 500
        if (@(Get-SxnuPorts) -contains $portName) { return $true }
    }
    return $false
}

function Open-Port([string]$portName, [int]$readTimeout) {
    $until = (Get-Date).AddSeconds(10)
    $reset = $false
    while ($true) {
        $port = New-Object IO.Ports.SerialPort $portName, 115200, 'None', 8, 'One'
        $port.DtrEnable = $true; $port.RtsEnable = $true
        $port.ReadTimeout = $readTimeout; $port.WriteTimeout = 2000
        try { $port.Open(); return $port }
        catch {
            $port.Dispose()
            if (-not $reset -and (Test-GenFailure $_)) {
                $reset = $true
                if (Reset-SxnuDevice $portName) { $until = (Get-Date).AddSeconds(10); continue }
            }
            if ((Get-Date) -ge $until) { throw "cannot open ${portName}: $($_.Exception.Message)" }
            Start-Sleep -Milliseconds 300
        }
    }
}

function Send-RebootFastboot([string]$portName) {
    $port = Open-Port $portName 200
    try {
        Start-Sleep -Milliseconds 150
        [void]$port.ReadExisting()
        $sess = $null; [long]$seq = 0
        for ($try = 1; $try -le 6 -and -not $sess; $try++) {
            $port.Write((New-SxnuFrame 'HELLO' '0000000000000000' 0))
            $buf = ''; $until = (Get-Date).AddSeconds(3)
            while ((Get-Date) -lt $until) {
                $c = $port.ReadExisting()
                if ($c) { $buf += $c } else { Start-Sleep -Milliseconds 30 }
                if ($buf -match 'SXNU1R \w{16} 00000000 HELLO [^\r\n]*') {
                    Write-Output "[USB-CTL] $portName $($Matches[0])"
                    if ($Matches[0] -match 'session=(\w{16}) last_seq=(\w+)') {
                        $sess = $Matches[1]
                        $seq = [Convert]::ToInt64($Matches[2], 16)
                    }
                    break
                }
            }
        }
        if (-not $sess) { throw "SXNU1 HELLO failed on $portName" }
        $seq++
        $frame = New-SxnuFrame 'REBOOT-FASTBOOT' $sess $seq
        Write-Output "[USB-CTL] TX: $($frame.Trim())"
        $port.Write($frame)
        $buf = ''; $until = (Get-Date).AddSeconds(3)
        while ((Get-Date) -lt $until) {
            try {
                $c = $port.ReadExisting()
                if ($c) { $buf += $c } else { Start-Sleep -Milliseconds 30 }
                if ($buf -match "SXNU1R \w{16} $($seq.ToString('x8')) REBOOT-FASTBOOT [^\r\n]*") {
                    Write-Output "[USB-CTL] $($Matches[0])"
                    break
                }
            } catch { break }
        }
    } finally {
        try { if ($port.IsOpen) { $port.Close() } } catch {}
        $port.Dispose()
    }
}

function Test-Fastboot { return ((& $fb devices) -join "`n") -match $Serial }

function Wait-Fastboot([int]$seconds) {
    $until = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $until) {
        if (Test-Fastboot) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

# One REBOOT-FASTBOOT through the first port that answers HELLO. $true when a port took it.
function Invoke-RebootFastboot {
    $ports = @(Wait-SxnuPorts 60)
    if (-not $ports.Count) { Write-Output "[USB-AUTO] no SXNU control port (VID_1209&PID_316D) present"; return $false }
    foreach ($p in $ports) {
        try { Send-RebootFastboot $p; return $true }
        catch { Write-Output "[USB-AUTO] ${p}: $($_.Exception.Message)" }
    }
    return $false
}

if (-not (Test-Path $BootImage)) { throw "BootImage not found: $BootImage" }

if (-not (Test-Fastboot)) {
    $ok = $false
    for ($round = 1; $round -le 2 -and -not $ok; $round++) {
        Write-Output "[USB-AUTO] round ${round}: device not in fastboot; sending SXNU1 REBOOT-FASTBOOT (ports: $(@(Get-SxnuPorts) -join ',') )"
        if (Invoke-RebootFastboot) { $ok = Wait-Fastboot 35 }
        if (-not $ok) { Write-Output "[USB-AUTO] round ${round}: not in fastboot after the request" }
    }
    if (-not $ok) { throw "Device $Serial did not reach fastboot after 2 REBOOT-FASTBOOT rounds" }
}

# 12-10: fastboot prints to stderr; called under a caller's 2>&1, PowerShell 5.1 + Stop turned that into an exception
# before the boot. Run it through cmd so stderr arrives as plain text.
& $fb devices
cmd /c "`"$fb`" getvar current-slot 2>&1"
cmd /c "`"$fb`" getvar slot-retry-count:b 2>&1"
cmd /c "`"$fb`" set_active b 2>&1"
if ($LASTEXITCODE -ne 0) { throw "fastboot set_active b failed" }
cmd /c "`"$fb`" boot `"$BootImage`" 2>&1"
if ($LASTEXITCODE -ne 0) { throw "fastboot boot failed" }

if ($LogPath) {
    Write-Output "[USB-AUTO] Waiting for the SXNU port to capture $CaptureSeconds s -> $LogPath..."
    $ports = @(Wait-SxnuPorts 45)
    if (-not $ports.Count) { throw "no SXNU port appeared within 45s" }
    $sp = Open-Port $ports[0] 500
    Write-Output "[$(Get-Date -Format 'HH:mm:ss')] Opened $($ports[0])"
    $sw = New-Object IO.StreamWriter($LogPath, $false, [Text.Encoding]::UTF8)
    $sw.AutoFlush = $true
    $buf = New-Object byte[] 4096
    $total = 0
    $end = (Get-Date).AddSeconds($CaptureSeconds)
    $opened = Get-Date
    $shots = @($ShotAt | Sort-Object)
    if ($shots.Count) { . (Join-Path $PSScriptRoot "usb-shot.inc.ps1") }
    try {
        while ((Get-Date) -lt $end) {
            if ($shots.Count -and ((Get-Date) - $opened).TotalSeconds -ge $shots[0]) {
                $at = $shots[0]; $shots = @($shots | Select-Object -Skip 1)
                $png = [IO.Path]::ChangeExtension($LogPath, $null).TrimEnd(".") + "-shot$at.png"
                try { Write-Output "[$(Get-Date -Format HH:mm:ss)] $(Invoke-UsbShot $sp $sw $png 200)" } catch { Write-Output "[$(Get-Date -Format HH:mm:ss)] screenshot error: $($_.Exception.Message)" }
            }
            try {
                $n = $sp.Read($buf, 0, $buf.Length)
                if ($n -gt 0) {
                    $total += $n
                    $sw.Write([Text.Encoding]::UTF8.GetString($buf, 0, $n))
                }
            } catch [System.TimeoutException] {
            } catch {
                Write-Output "[$(Get-Date -Format 'HH:mm:ss')] Read error: $($_.Exception.Message)"
                break
            }
        }
    } finally {
        $sw.Close(); $sp.Close(); $sp.Dispose()
    }
    Write-Output "[$(Get-Date -Format 'HH:mm:ss')] Captured $total bytes to $LogPath"
}
