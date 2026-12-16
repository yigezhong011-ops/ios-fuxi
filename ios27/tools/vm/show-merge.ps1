# 12-16 Claude: prepares the merged image 6226e46-nm22 for the user (sound + PM8550B haptics + camera service + smoothness).
# Same arguments as the accepted runs merge2a/merge2b, without simulated touch and without the
# timed return to fastboot. Only writes the image file; start it with fastboot boot (temporary), nothing is flashed.
$src = Get-Content 'E:\DSH-Fuxi\ios27\claude\run-bb-ui-u2.ps1' -Raw -Encoding UTF8
$cut = $src.IndexOf("`$fb = & 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe' devices"); if ($cut -lt 0) { throw 'cut point not found' }
$src = $src.Substring(0, $cut).Replace('if ($ShortAutoFb) { "afb=$AutoFb" } else { "fuxi-auto-fb=$AutoFb" }', '"afb=0"')
if ($src -notmatch '"afb=0"') { throw 'auto return not removed' }
$prepare = [scriptblock]::Create($src)
$extra = @('fc=1','dj=org.unixnu.fuxi.logdump','omgl=1','olus=3','olva=1','sif=1','fih=1','isp=1','sih=1','gda=6','gpu-llcc=1','phase1-obs=1','nm-ubwc-shadow=1','tfo=5','fvb=2','camera=1','olcp=1','oltr=1','olrg=1','olgp=1')
$rename = @('disable-jobs=dj','offline-mobile-graphics-load=omgl','offline-legacy-unit-scale=olus','offline-legacy-validate=olva','sheng-ipa-fw=sif','fuxi-ipa-hs=fih','fuxi-ipa-smp2p=isp','sheng-ipa-hw=sih','fuxi-cc=fc','offline-legacy-cpu-present=olcp','offline-legacy-transfer=oltr','offline-legacy-register=olrg','offline-legacy-gop=olgp','touch-follow=tfo')
& $prepare -RunId 'local:/mnt/e/DSH-Fuxi/ios27/vm-out/6226e46-nm22/boot.img' -Tag daily -Name showMerge -Extra $extra -Drop 'offline-mobile-graphics-load=1','offline-legacy-unit-scale=3','offline-legacy-validate=1','offline-legacy-cpu-present=1','offline-legacy-transfer=1','offline-legacy-register=1','offline-legacy-gop=1' -Rename $rename -AddonRemove 'fp-engines/libCoreFP.so','fp-engines/5b7212f1-00000004.bin' -Bbfw -BbfwDir 'Mav25-plist' -ShortAutoFb -NoTsim -KeepAppleID
