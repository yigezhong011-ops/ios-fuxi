# Claude 11-28 19:2x: flash daily-wdnd into boot_b (user OK "刷进 boot_b"). Backup = current boot_b image (daily-wd, ledger sha d76d042d).
$fb = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$ctl = 'E:\DSH-Fuxi\dump\wsl\ctl-run.ps1'
$img = 'E:\DSH-Fuxi\boot-ci-grandslam-14p-8c2s3-475g-eph1-daily-wdnd.img'
$cur = 'E:\DSH-Fuxi\boot-ci-grandslam-14p-8c2s3-475g-eph1-daily-wd.img'
$bk = "E:\DSH-Fuxi\backup\boot_b\boot_b-$(Get-Date -f yyyyMMdd-HHmm)-before-eph1-daily-wdnd.img"
$curSha = (Get-FileHash $cur -Algorithm SHA256).Hash.ToLower()
if (-not $curSha.StartsWith('d76d042d')) { "current boot_b image sha mismatch: $curSha"; exit 1 }
Copy-Item $cur $bk
$bkSha = (Get-FileHash $bk -Algorithm SHA256).Hash.ToLower()
if ($bkSha -ne $curSha) { "backup copy mismatch"; exit 1 }
"backup: $bk ($($bkSha.Substring(0,8)))"
$sha = (Get-FileHash $img -Algorithm SHA256).Hash.ToLower()
"image sha: $sha"
if (-not [bool](& $fb devices)) {
  $p = Start-Process powershell -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$ctl,'-Name','tofb','-Attach','-Ios','-Steps','"wait 1"' -WindowStyle Hidden -PassThru
  for ($i = 0; $i -lt 150 -and -not [bool](& $fb devices); $i++) { Start-Sleep 1 }
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
}
if (-not [bool](& $fb devices)) { "phone not in fastboot"; exit 2 }
& $fb flash boot_b $img 2>&1 | Select-Object -Last 2
& $fb getvar slot-retry-count:b 2>&1 | Select-String retry
& $fb set_active b 2>&1 | Select-Object -Last 1
Add-Content E:\DSH-Fuxi\boot_b-ledger.txt "$(Get-Date -f 'yyyy-MM-dd HH:mm:ss zzz') | flashed boot_b | $img | sha256=$sha | backup=$bk (sha256=$($bkSha.Substring(0,8))...) | note: daily-wd minus sheng-gpu-dcvs=1 (GPU DCVS suspected for the silent hard hangs); temp boot 797 s no hang (600 s idle), fps p10 71 p50 85 p90 91; user OK"
& $fb reboot 2>&1 | Select-Object -Last 1
"flashed and rebooting"
