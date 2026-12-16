# 流畅度测试镜像（Claude 2026-12-09）：日常参数（基带关），加 GPU 帧率日志和更快的 GPU 升频
param([Parameter(Mandatory)][string]$RunId, [string]$Tag = 'v11', [string]$Name = 'smooth', [string[]]$Extra = @())
$out = "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag"
New-Item -ItemType Directory -Force "E:\DSH-Fuxi\ios27\stage8-unified-$Tag" | Out-Null
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', $out,
    '--out-name', "boot-$Tag-$Name.img", '--tmp-tag', "$Tag-$Name",
    '--extra-args', 'fuxi-no-appleid-fix=1', 'gpu-dcvs-span=1', 'fuxi-auto-fb=600') + $Extra + @('--drop-args', 'bluetooth=1', 'wifi-aj=1')
wsl -e python3 @argv
