# Claude 11-27: same-condition fps A/B, turbo (btturbo) vs no turbo (a1179bt), alternating; parks the phone in fastboot at the end.
param([int]$Rounds = 2, [string[]]$Names = @('btturbo', 'a1179bt'))
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$imgs = $Names | ForEach-Object { "boot-ci-grandslam-14p-8c2s3-475g-eph1-$_" }
for ($r = 1; $r -le $Rounds; $r++) {
  foreach ($n in $imgs) {
    "=== round $r $n $(Get-Date -Format HH:mm:ss)"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File E:\DSH-Fuxi\dump\wsl\auto-test-img.ps1 -Name $n -Tries 1 2>&1
    $out | Select-String -Pattern 'active windows|GAVE UP|hang|crash: ' | ForEach-Object { $_.Line }
    if ($out -match 'GAVE UP') { 'stop: boot failed'; exit 3 }
  }
}
# park: wait for boot_b's COM3, send REBOOT -> fastboot
for ($i = 0; $i -lt 90 -and -not (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_1209' }); $i++) { Start-Sleep 2 }
Start-Sleep 20
& powershell -NoProfile -ExecutionPolicy Bypass -File E:\DSH-Fuxi\dump\wsl\ctl-run.ps1 -Name park -Attach -Ios -Steps 'wait 1' *> $null
for ($j = 0; $j -lt 60 -and -not (& $fb devices); $j++) { Start-Sleep 1 }
"parked: $(& $fb devices) $(Get-Date -Format HH:mm:ss)"
