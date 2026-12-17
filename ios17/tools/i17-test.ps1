# i17-test.ps1 -Img PATH -Name LABEL [-Check]: one safe iOS 17 run with "fastboot boot" (nothing is flashed).
# Refuses to boot unless the image has the watchdog, its boot deadline, the timed return, USB control and touch,
# and the bootloader answers on slot b. -Check only tests the image's arguments.
param([Parameter(Mandatory)][string]$Img, [Parameter(Mandatory)][string]$Name, [switch]$Check, [string]$MySteps, [switch]$NoWait)
$fb='E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'; $W='E:\DSH-Fuxi\dump\wsl'
$img2=(Resolve-Path -LiteralPath $Img).Path; $wp='/mnt/' + $img2.Substring(0,1).ToLower() + $img2.Substring(2).Replace('\','/')
$line = (& wsl.exe -e python3 -I /mnt/e/DSH-Fuxi/dump/wsl/img-args.py $wp) | Where-Object { $_ -like 'ARGS *' }
$have = "$line" -split '\s+'
$need='fuxi-hwdt=32','fuxi-hwdt-boot=90','fuxi-hwdt-stall=15','fuxi-hwdt-test=540','qcom-usb-debug=1','qcom-usb-ctl=1','fuxi-touch=4','fuxi-buttons=1','use_contiguous_hint=0','dk=0','sheng-disable-watchdogd=1'
$miss = $need | Where-Object { $have -notcontains $_ }
if ($miss) { "REFUSED, image lacks: $($miss -join ' ')"; exit 1 }
"safety arguments OK ($($need.Count)/$($need.Count))"; if ($Check) { exit 0 }
function Ask([string]$a, [int]$s = 15) {
  $e='E:\DSH-Fuxi\logs\fb-ask.txt'; $p=Start-Process $fb $a -NoNewWindow -PassThru -RedirectStandardError $e -RedirectStandardOutput "$e.out"
  if (-not $p.WaitForExit($s*1000)) { $p.Kill(); return 'NO ANSWER' }
  return ((Get-Content $e -Raw) + ' ' + (Get-Content "$e.out" -Raw))
}
if ((Ask 'getvar current-slot') -notmatch 'current-slot:\s*b') { 'REFUSED: bootloader does not answer, or is not on slot b'; exit 2 }
$null = Ask 'set_active b'; $r = Ask 'getvar slot-retry-count:b'
if ($r -notmatch 'slot-retry-count:b:\s*([2-9])') { "REFUSED: retry count $r"; exit 3 }
$t0=Get-Date; "$(Get-Date -Format HH:mm:ss) boot $Name"
$r = Ask "boot `"$img2`"" 90; if ($r -notmatch 'Booting\s+OKAY') { "boot failed: $r"; exit 4 }
$page = ';swipe 300 400 60 400 250;wait 2;swipe 60 400 300 400 250;wait 2' * 6
$steps = 'wait 100;home;wait 4' + $page + ';swipe 180 2 180 500 300;wait 3;home;wait 4;swipe 340 2 340 400 300;wait 3;home;wait 4;tap 180 400;wait 6;home;wait 4' + $page + ';wait 420'
if ($MySteps) { $steps = $MySteps }
& "$W\ctl-run.ps1" -Name $Name -Attach -Ios -NoReboot -Timeout 200 -Steps $steps
if ($NoWait) { exit 0 }
while (((Get-Date)-$t0).TotalSeconds -lt 900) {
  if ((& $fb devices) -match 'fastboot') { "back in fastboot after $([int]((Get-Date)-$t0).TotalSeconds) s"; exit 0 }
  Start-Sleep 5 }
'NOT back in fastboot within 15 min'; exit 6
