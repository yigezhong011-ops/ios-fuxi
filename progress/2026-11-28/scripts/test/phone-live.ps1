# phone-live.ps1 [-BootSec 120] [-IdleSec 90] [-LostSec 60] [-MaxMin 600]
# Claude 2026-11-28: real-time phone watch. Unlike phone-state.ps1 -Watch it does NOT exit on ordinary changes
# (leaving fastboot, COM3 appearing): it keeps watching and exits only on a problem, so a background run notifies us:
#   HANG   : left fastboot, no COM3 after BootSec (stuck at Mi logo / UniXNU screen; watchdog did not bite)
#   STALL  : COM3 present, the COM3 log started in this boot stops growing for IdleSec (freeze)
#   LOST   : COM3 disappeared and fastboot did not come back within LostSec (panic / reboot loop)
# Every state change goes to E:\DSH-Fuxi\logs\phone-live.log with a timestamp. Polls every 3 s.
param([int]$BootSec = 120, [int]$IdleSec = 45, [int]$LostSec = 60, [int]$MaxMin = 600, [switch]$Booting)
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$out = 'E:\DSH-Fuxi\logs\phone-live.log'
function Say($m) { $l = "$(Get-Date -Format 'MM-dd HH:mm:ss') $m"; $l; Add-Content -Path $out -Value $l -Encoding utf8 }
function Mode {
  if (((& $fb devices 2>$null) -join ' ').Trim()) { return 'fastboot' }
  # present devices only: GetPortNames() reads the registry and still lists COM3 right after fastboot boot (11-28)
  if (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match '\(COM3\)' }) { return 'com3' }
  return 'none'
}
function Tail-Log($l) {
  if (-not $l) { return }
  "log: $($l.Name) len $($l.Length)"
  Get-Content $l.FullName -Tail 4 | ForEach-Object { 'tail: ' + $_.Substring(0, [Math]::Min(180, $_.Length)) }
}
$mode = Mode; $since = Get-Date; $bootStart = $null; $bootLog = $null
if ($Booting -and $mode -ne 'fastboot') { $bootStart = $since }   # started mid-boot: track this boot too
Say "start: $mode"
$t0 = Get-Date
while (((Get-Date) - $t0).TotalMinutes -lt $MaxMin) {
  Start-Sleep 3
  $n = Mode; $now = Get-Date
  if ($n -ne $mode) {
    Say "$mode -> $n after $([int]($now - $since).TotalSeconds) s"
    # 11-28: all3bb3 hung 16 s after launchd, the watchdog took it to fastboot 50 s later and nothing alerted (user saw it first)
    if ($n -eq 'fastboot' -and $bootLog -and ($now - $bootStart).TotalSeconds -lt 240 -and
        (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'auto-test-img' })) {
      Say "ALERT FASTBOOT: back in fastboot $([int]($now - $bootStart).TotalSeconds) s after boot, mid-test (hang -> watchdog, or panic)"; Tail-Log $bootLog; exit 5 }
    if ($mode -eq 'fastboot') { $bootStart = $now; $bootLog = $null }
    $mode = $n; $since = $now
  }
  $age = ($now - $since).TotalSeconds
  if ($mode -eq 'none' -and $bootStart -and -not $bootLog -and $age -gt $BootSec) {
    Say "ALERT HANG: left fastboot $([int]$age) s ago, no COM3 (stuck at logo/UniXNU, watchdog did not bite)"; exit 2 }
  if ($mode -eq 'none' -and $bootLog -and $age -gt $LostSec) {
    Say "ALERT LOST: COM3 gone $([int]$age) s, no fastboot"; Tail-Log $bootLog; exit 3 }
  if ($mode -eq 'com3') {
    if (-not $bootLog -and $bootStart) {
      $l = Get-ChildItem 'E:\DSH-Fuxi\logs\com3-*.log' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $bootStart } |
        Sort-Object LastWriteTime | Select-Object -Last 1
      if ($l) { $bootLog = $l; Say "boot log: $($l.Name)" }
    }
    if ($bootLog) {
      $bootLog.Refresh(); $idle = ($now - $bootLog.LastWriteTime).TotalSeconds
      # only while a test is attached: after auto-test's REBOOT the phone boots boot_b and nobody writes the log (11-28 false alert)
      $testing = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'auto-test-img|ctl-run' }
      if ($idle -gt $IdleSec -and $testing) { Say "ALERT STALL: $($bootLog.Name) silent $([int]$idle) s"; Tail-Log $bootLog; exit 4 }
    }
  }
  if ($mode -eq 'fastboot') { $bootLog = $null; $bootStart = $null }
}
Say "no alert in $MaxMin min"
