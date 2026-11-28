# auto-test-img.ps1 -Name <image name without .img> : temp boot (never flashes), swipe test over USB, fps + crash check, back to boot_b.
param([string]$Name, [int]$Tries = 2, [switch]$AttachOnly, [switch]$Early, [int]$At = 150)
# -Early: attach COM3 right after fastboot boot (ctl-run waits for the port), so the log has the whole boot; steps start at 150 s.
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$ctl = 'E:\DSH-Fuxi\dump\wsl\ctl-run.ps1'
$img = "E:\DSH-Fuxi\$Name.img"
if (-not (Test-Path $img)) { "no image $img"; exit 1 }
function In-Fastboot { [bool](& $fb devices) }
function To-Fastboot {
  if (In-Fastboot) { return }
  # 11-28: tofb's ctl-run can stay alive after the phone is in fastboot (blocked the run twice): start it, then kill it once fastboot shows
  $p = Start-Process powershell -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$ctl,'-Name','tofb','-Attach','-Ios','-Steps','"wait 1"' -WindowStyle Hidden -PassThru
  for ($i = 0; $i -lt 120 -and -not (In-Fastboot); $i++) { Start-Sleep 1 }
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
}
$ok = [bool]$AttachOnly
for ($t = 1; $t -le $Tries -and -not $ok; $t++) {
  To-Fastboot
  "try ${t}: retry-count $(& $fb getvar slot-retry-count:b 2>&1 | Select-String 'retry')"
  & $fb set_active b 2>&1 | Out-Null
  & $fb boot $img 2>&1 | Select-Object -Last 1
  if ($Early) { $ok = $true; break }
  Start-Sleep 150
  if (In-Fastboot) { "try ${t}: early boot hang (watchdog to fastboot)"; continue }
  $ok = $true
}
if (-not $ok) { & $fb set_active b 2>&1 | Out-Null; & $fb reboot 2>&1 | Out-Null; "GAVE UP: no boot in $Tries tries; back to boot_b"; exit 2 }
# lock screen -> home, 24 page swipes, screenshots before/after, control centre for blur
$steps = 'tap 180 400;wait 2;shot lock;home;wait 3;shot home0;' + ((1..12 | ForEach-Object { 'swipe 300 400 60 400 250;wait 1;swipe 60 400 300 400 250;wait 1' }) -join ';') + ';shot home1;swipe 340 5 340 500 300;wait 2;shot cc;home;wait 2;tap 139 580;wait 15;shot settings;home;wait 2'
# 11-28: Settings icon = home page 1, row 5 col 2 (540x1200 shot 208,870 / 1.5): checks the Wi-Fi and Cellular rows (MG cache)
if ($Early) { $steps = "at $At;" + $steps }
& powershell -NoProfile -ExecutionPolicy Bypass -File $ctl -Name "at-$Name" -Attach -Ios -Timeout ($At + 200) -Steps $steps 2>&1 | Select-Object -Last 8
$log = Get-ChildItem "E:\DSH-Fuxi\logs\com3-at-$Name-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1
if ($log) {
  $p = $log.FullName -replace '^E:', '/mnt/e' -replace '\\', '/'
  wsl.exe -u root -- python3 -I "/mnt/c/Users/<user>/AppData/Local/Temp/claude/<session>/scratchpad/flips.py" $p
  "crash lines:"; Select-String -Path $log.FullName -Pattern 'SIGBUS|signal 10|EXC_BAD_ACCESS|backboardd\S* .*(exited|signal \d)|gpu hangcheck|gpu recover|open refused' | Select-Object -First 15 | ForEach-Object { $_.Line }
  "cpu top:"; Select-String -Path $log.FullName -Pattern 'fuxi cpu top' | Select-Object -Last 3 | ForEach-Object { $_.Line }
}
# ctl-run sent REBOOT at the end -> fastboot; back to the daily slot
for ($i = 0; $i -lt 60 -and -not (In-Fastboot); $i++) { Start-Sleep 1 }
& $fb set_active b 2>&1 | Out-Null; & $fb reboot 2>&1 | Out-Null
"done: back to boot_b"
