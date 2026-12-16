# 12-16 Claude: sound test image nm18 (Mrioosts sound code, audio=1), logdump on for audiomxd, mediaplaybackd, Preferences; same arguments as the
# timed return to fastboot. Temporary start (fastboot boot) only, nothing is flashed.
$src = Get-Content 'E:\DSH-Fuxi\ios27\claude\run-bb-ui-u2.ps1' -Raw -Encoding UTF8
$cut = $src.IndexOf("`$fb = & 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe' devices"); if ($cut -lt 0) { throw 'cut point not found' }
$src = $src.Substring(0, $cut).Replace('if ($ShortAutoFb) { "afb=$AutoFb" } else { "fuxi-auto-fb=$AutoFb" }', '"afb=0"')
if ($src -notmatch '"afb=0"') { throw 'auto return not removed' }
$prepare = [scriptblock]::Create($src)
$extra = @('fc=1','omgl=1','olus=3','olva=1','sif=1','fih=1','isp=1','sih=1','gda=6','gpu-llcc=1','phase1-obs=1','nm-ubwc-shadow=1','tfo=5','olcp=1','oltr=1','audio=1')
$rename = @('offline-mobile-graphics-load=omgl','offline-legacy-unit-scale=olus','offline-legacy-validate=olva','sheng-ipa-fw=sif','fuxi-ipa-hs=fih','fuxi-ipa-smp2p=isp','sheng-ipa-hw=sih','fuxi-cc=fc','offline-legacy-cpu-present=olcp','offline-legacy-transfer=oltr','touch-follow=tfo')
& $prepare -RunId 'local:/mnt/e/DSH-Fuxi/ios27/vm-out/4711a76-nm18/boot.img' -Tag daily -Name showN18s -Extra $extra -Drop 'offline-mobile-graphics-load=1','offline-legacy-unit-scale=3','offline-legacy-validate=1','offline-legacy-cpu-present=1','offline-legacy-transfer=1' -Rename $rename -AddonRemove 'fp-engines/libCoreFP.so','fp-engines/5b7212f1-00000004.bin' -Bbfw -BbfwDir 'Mav25-plist' -ShortAutoFb -NoTsim -KeepAppleID -LogdumpList '/mnt/e/DSH-Fuxi/ios27/claude/logdump-processes-sound.txt'
