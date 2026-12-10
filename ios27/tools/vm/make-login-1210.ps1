# 用户回来登录用的合并镜像（Claude 2026-12-10 晚）：49ef510 本地 APPLEID=1（流畅 + Apple ID + fpengine + Wi-Fi 自动加入 + 基带 modem15）。
# 和测试版的区别：不带 afb（不会到点自己重启，登录不会被打断）、不带模拟触控。看门狗照常（内核默认 20 s，开机期限 90 s，panic 也回 fastboot）。
# 只用 fastboot boot 临时启动，不刷 boot_b。
$ErrorActionPreference = 'Stop'
$name = 'boot-daily-login-49ef510.img'
$argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', 'local:/mnt/e/DSH-Fuxi/ios27/vm-out/49ef510-daily-local/boot.img',
    '--out-dir', '/mnt/e/DSH-Fuxi/ios27/stage8-unified-daily', '--out-name', $name, '--tmp-tag', 'daily-login', '--extra-args', 'fuxi-modem=15',
    '--drop-args', 'bluetooth=1')
$prep = wsl -e python3 @argv 2>&1
if (-not ($prep -match '6-POINT CHECK: PASS')) { $prep | Select-Object -Last 5; throw 'prep failed' }
$prep | Select-String 'boot-args' | Select-Object -Last 1
"E:\DSH-Fuxi\ios27\stage8-unified-daily\$name"
