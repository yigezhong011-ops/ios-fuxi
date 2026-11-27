# phone-live.ps1 [-MaxSec 600] [-UntilIos] : polls every 2 s and prints a line on EVERY state change (fastboot / COM3 / none),
# with the time. -UntilIos exits once COM3 (iOS) has been up for 20 s; also exits when the phone stays in fastboot 30 s (hang -> watchdog).
# Written 11-27 after phone-state -Watch (10 s, exit on first change) missed a fastboot return.
param([int]$MaxSec = 600, [switch]$UntilIos)
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
function Get-Mode {
  if ([bool](& $fb devices 2>$null)) { return 'fastboot' }
  if ([System.IO.Ports.SerialPort]::GetPortNames() -contains 'COM3') { return 'iOS (COM3)' }
  'no USB'
}
$t0 = Get-Date; $last = ''; $since = Get-Date
while (((Get-Date) - $t0).TotalSeconds -lt $MaxSec) {
  $m = Get-Mode
  if ($m -ne $last) { '{0} {1}' -f (Get-Date -Format 'HH:mm:ss'), $m; $last = $m; $since = Get-Date }
  $held = ((Get-Date) - $since).TotalSeconds
  if ($UntilIos -and $m -eq 'iOS (COM3)' -and $held -ge 20) { 'iOS up 20 s: boot OK'; exit 0 }
  if ($m -eq 'fastboot' -and $held -ge 30 -and ((Get-Date) - $t0).TotalSeconds -gt 40) { 'IN FASTBOOT 30 s: boot failed or waiting'; exit 2 }
  if ($m -eq 'no USB' -and $held -ge 150) { 'NO USB 150 s: stuck mid-boot or unplugged'; exit 4 }
  Start-Sleep 2
}
"timeout $MaxSec s, last: $last"; exit 3
