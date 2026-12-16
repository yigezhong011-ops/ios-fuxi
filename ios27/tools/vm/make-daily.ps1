# 日常候选镜像（Claude 2026-12-09）：开基带（ADSP 正常启动、串口不停）、CommCenter 默认关（v17 起）、gpu-preempt=0（不再有 1 秒以上的 GPU 卡死）。
# 不带 fuxi-auto-fb、不带模拟触控。Apple ID 注入关（fuxi-no-appleid-fix 改名为 smp，读到 smp=1）。只用 fastboot boot 临时启动，不刷 boot_b。
param([Parameter(Mandatory)][string]$RunId, [Parameter(Mandatory)][string]$Tag)
$ErrorActionPreference = 'Stop'
$dir = "E:\DSH-Fuxi\ios27\stage8-unified-$Tag"; New-Item -ItemType Directory -Force $dir | Out-Null
$name = "boot-$Tag-daily-modem15-preempt0.img"
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag",
    '--out-name', $name, '--tmp-tag', "$Tag-daily", '--extra-args', 'fuxi-modem=15', 'gpu-preempt=0', '--drop-args', 'bluetooth=1', 'wifi-aj=1')
$prep = wsl -e python3 @argv 2>&1
if (-not ($prep -match '6-POINT CHECK: PASS')) { $prep | Select-Object -Last 5; throw 'prep failed' }
wsl -e python3 -I /mnt/e/DSH-Fuxi/ios27/claude/patch-argname.py "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag/$name" 'fuxi-no-appleid-fix=smp'
if ($LASTEXITCODE) { throw 'argname patch failed' }
"$dir\$name"
