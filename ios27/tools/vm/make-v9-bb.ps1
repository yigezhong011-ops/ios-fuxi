# 生成 v9 基带测试镜像（Claude 2026-12-09）
# 固件是苹果二进制：只从 E:\DSH-Fuxi\fw-mav25\Mav25-trunc 注入本地镜像，不进仓库、不进 CI。
param([Parameter(Mandatory)][string]$RunId, [string]$Tag = 'v9', [int]$AutoFb = 150)
$fw = 'E:\DSH-Fuxi\fw-mav25\Mav25-trunc'
$addon = @("etc/logdump/processes.txt=/mnt/e/DSH-Fuxi/ios27/claude/logdump-processes-baseband.txt")
foreach ($f in Get-ChildItem $fw -File) {
    $addon += "baseband-fw/standalone/Baseband/Mav25/$($f.Name)=/mnt/e/DSH-Fuxi/fw-mav25/Mav25-trunc/$($f.Name)"
}
$out = "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag"
New-Item -ItemType Directory -Force "E:\DSH-Fuxi\ios27\stage8-unified-$Tag" | Out-Null
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', $out,
    '--out-name', "boot-$Tag-modem15-bbfw-autofb$AutoFb-oldseed.img", '--tmp-tag', "$Tag-bbfw$AutoFb",
    '--extra-args', 'fuxi-modem=15', 'fuxi-no-appleid-fix=1', "fuxi-auto-fb=$AutoFb",
    '--drop-args', 'bluetooth=1', 'wifi-aj=1', '--addon-file') + $addon
wsl -e python3 @argv
