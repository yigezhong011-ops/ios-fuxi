param([string]$Name, [string]$Img = '4b253e7-up', [string[]]$More = @(), [string[]]$MoreRename = @(), [string]$Olus = '3', [string]$Ts = '1120')
# 12-16: nm10b also takes two screenshots while Safari (app 32) is open, to see whether it is the app or the icon menu
$shots = if ($Name -like 'nmU*log') { @(202,203) } elseif ($Name -eq 'nm10b') { @(110,202,203,320) } else { @(110,320) }
$extra = @('fc=1','dj=org.unixnu.fuxi.logdump','omgl=1',"olus=$Olus",'olva=1','sif=1','fih=1','isp=1','sih=1','gda=6','gpu-llcc=1') + $More + @('olcp=1','oltr=1','olrg=1','olgp=1')
if ($Name -like '*log') { $extra = @($extra | Where-Object { $_ -ne 'dj=org.unixnu.fuxi.logdump' }) }  # 12-16: a name ending in log keeps the system log
$rename = @('disable-jobs=dj','offline-mobile-graphics-load=omgl','offline-legacy-unit-scale=olus','offline-legacy-validate=olva','sheng-ipa-fw=sif','fuxi-ipa-hs=fih','fuxi-ipa-smp2p=isp','sheng-ipa-hw=sih','fuxi-cc=fc','offline-legacy-cpu-present=olcp','offline-legacy-transfer=oltr','offline-legacy-register=olrg','offline-legacy-gop=olgp') + $MoreRename
$ll = @{}; if ($Name -like '*log') { $ll = @{ LogdumpList = '/mnt/e/DSH-Fuxi/ios27/claude/logdump-processes-bkb.txt' } }  # log runs watch the render server
if ($Name -like 'sym*log') { $ll = @{ LogdumpList = '/mnt/e/DSH-Fuxi/ios27/claude/logdump-processes-sym.txt' } }  # 12-16: SpringBoard prints function names
& 'E:\DSH-Fuxi\ios27\claude\run-bb-ui-u2.ps1' @ll -RunId "local:/mnt/e/DSH-Fuxi/ios27/vm-out/$Img/boot.img" -Tag daily -Name $Name -Extra $extra -Drop 'offline-mobile-graphics-load=1','offline-legacy-unit-scale=3','offline-legacy-validate=1','offline-legacy-cpu-present=1','offline-legacy-transfer=1','offline-legacy-register=1','offline-legacy-gop=1' -Rename $rename -AddonRemove 'fp-engines/libCoreFP.so','fp-engines/5b7212f1-00000004.bin' -Bbfw -BbfwDir 'Mav25-plist' -ShortAutoFb -Apps -Ts $Ts -AutoFb 330 -KeepAppleID -ShotAt $shots *> "E:\DSH-Fuxi\ios27\stage8-unified-daily\$Name-runner.txt"
# 12-15: clean up after each run so E: does not fill (repacked image ~163 MB on E:, WSL temp ~200 MB inside the sparse vhdx)
Remove-Item "E:\DSH-Fuxi\ios27\stage8-unified-daily\boot-daily-bb-$Name.img" -ErrorAction SilentlyContinue
wsl -e rm -rf "/root/fuxi/tmp/daily-bb-$Name"
