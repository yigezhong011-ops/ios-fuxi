# 12-12 Claude: 日常镜像（不是测试镜像）：基带 IPA 四参数 + 流畅度参数，不带 afb（自动回 fastboot）和 ts（模拟触控）。
# 源镜像 2f68413（= 0f4727b），参数与 merge2 相同，另外保留蓝牙和 Wi-Fi 自动加入。只打包，不上机。
$ErrorActionPreference = 'Stop'
$out = 'E:\DSH-Fuxi\ios27\daily-1212'; New-Item -ItemType Directory -Force $out | Out-Null
$img = 'boot-ios27-daily-1212-bb.img'
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', 'local:/mnt/e/DSH-Fuxi/ios27/vm-out/2f68413-daily-local/boot.img',
    '--out-dir', '/mnt/e/DSH-Fuxi/ios27/daily-1212', '--out-name', $img, '--tmp-tag', 'daily-1212',
    '--extra-args', 'fmo=15', 'fc=1', 'dj=org.unixnu.fuxi.logdump', 'omgl=1', 'olus=3', 'sif=1', 'fih=1', 'isp=1', 'sih=1',
    '--drop-args', 'offline-mobile-graphics-load=1', 'offline-legacy-unit-scale=3', '--adt-udid2')
foreach ($f in Get-ChildItem 'E:\DSH-Fuxi\fw-mav25\Mav25-trunc' -File) { $argv += @('--addon-file', "baseband-fw/standalone/Baseband/Mav25/$($f.Name)=/mnt/e/DSH-Fuxi/fw-mav25/Mav25-trunc/$($f.Name)") }
$prep = wsl -e python3 @argv 2>&1
$prep | Select-String 'boot-args|AssertionError|6-POINT' | Select-Object -Last 4
if (-not ($prep -match '6-POINT CHECK: PASS')) { throw 'prep failed' }
$pairs = @('fuxi-tsim=vsync', 'disable-jobs=dj', 'offline-mobile-graphics-load=omgl', 'offline-legacy-unit-scale=olus', 'sheng-ipa-fw=sif',
    'fuxi-ipa-hs=fih', 'fuxi-ipa-smp2p=isp', 'sheng-ipa-hw=sih', 'fuxi-cc=fc', 'fuxi-modem=fmo')
wsl -e python3 -I /mnt/e/DSH-Fuxi/ios27/claude/patch-argname.py "/mnt/e/DSH-Fuxi/ios27/daily-1212/$img" @pairs
if ($LASTEXITCODE) { throw 'argname patch failed' }
"OK $out\$img"
