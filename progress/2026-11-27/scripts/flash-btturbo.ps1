# flash-btturbo.ps1: boot_b a1179bt (630390b2) -> btturbo; user delegated 11-27 ("按照你的想法")

$ErrorActionPreference = 'Stop'
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$ctl = 'E:\DSH-Fuxi\dump\wsl\ctl-run.ps1'
$new = 'E:\DSH-Fuxi\boot-ci-grandslam-14p-8c2s3-475g-eph1-btturbo.img'
$old = 'E:\DSH-Fuxi\boot-ci-grandslam-14p-8c2s3-475g-eph1-a1179bt.img'
$bak = "E:\DSH-Fuxi\backup\boot_b\boot_b-$(Get-Date -Format 'yyyyMMdd-HHmm')-before-eph1-btturbo.img"
$hn = (Get-FileHash $new).Hash.ToLower(); $ho = (Get-FileHash $old).Hash.ToLower()
if (-not $hn.StartsWith('5d3ffa15')) { throw "new image hash $hn" }
if (-not $ho.StartsWith('630390b2')) { throw "old image hash $ho" }
Copy-Item $old $bak
if ((Get-FileHash $bak).Hash.ToLower() -ne $ho) { throw 'backup hash mismatch' }
"backup ok: $bak"
$ErrorActionPreference = 'Continue'
if (-not [bool](& $fb devices)) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $ctl -Name tofb -Attach -Ios -Steps 'wait 1' *> $null
  for ($i = 0; $i -lt 60 -and -not [bool](& $fb devices); $i++) { Start-Sleep 1 }
}
if (-not [bool](& $fb devices)) { throw 'not in fastboot' }
& $fb getvar slot-retry-count:b 2>&1 | Select-String 'retry'
& $fb set_active b 2>&1 | Select-Object -Last 1
cmd /c "`"$fb`" flash boot_b $new 2>&1"
if ($LASTEXITCODE -ne 0) { throw 'flash failed' }
Add-Content E:\DSH-Fuxi\boot_b-ledger.txt ("{0} | flashed boot_b | {1} | sha256={2} | backup={3} (sha256={4}...) | note: a1179bt + kernel 4262205 (Kerfand turbo CpuFreqProbe) + sheng-cpufreq-turbo=1, -fuxi-oslog; temp boot X3 3187 MHz, p50 61 p90 83 (was 44/60), bluetoothd 0%; user delegated" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'), $new, $hn, $bak, $ho.Substring(0,8))
& $fb set_active b 2>&1 | Select-Object -Last 1
& $fb reboot 2>&1 | Select-Object -Last 1
'flashed, rebooting'

