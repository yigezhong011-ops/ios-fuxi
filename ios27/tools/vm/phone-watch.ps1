# 手机状态实时监听（Claude 2026-12-09）。只读：fastboot devices、USB 串口是否存在、最新串口日志是否在增长；不打开串口。
# 每 5 s 查一次，状态变化写入 phone-watch.log 并退出（后台运行时用来通知；看完再重新启动）。
# 状态：fastboot / iOS 运行中（串口在写）/ iOS 串口静默 N 秒 / 无 USB 设备
param([int]$StaleSec = 30, [int]$MaxSec = 3600)
$fbexe = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$logf = 'E:\DSH-Fuxi\ios27\claude\phone-watch.log'
function Get-State {
    $fb = (& $fbexe devices 2>$null) -match 'fastboot'
    $com = [bool](Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match '\(COM4\)' })
    $l = Get-ChildItem 'E:\DSH-Fuxi\ios27\stage8-unified-v1*' -Filter '*-com.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
    $age = if ($l) { [int]((Get-Date) - $l.LastWriteTime).TotalSeconds } else { 9999 }
    $mode = if ($fb) { 'fastboot' } elseif ($com -and $age -le $StaleSec) { 'iOS 运行中' } elseif ($com) { 'iOS 串口静默' } else { '无 USB 设备' }
    $t = ''
    if ($l -and -not $fb) { $m = Select-String -Path $l.FullName -Pattern 'snap-io t=(\d+)s' | Select-Object -Last 1; if ($m) { $t = "t=$($m.Matches[0].Groups[1].Value)s" } }
    [pscustomobject]@{ Mode = $mode; Log = if ($l) { $l.Name } else { '' }; T = $t; Age = $age }
}
$s = Get-State; $t0 = Get-Date
"$(Get-Date -Format HH:mm:ss) 开始：$($s.Mode) $($s.T) $($s.Log)" | Tee-Object -FilePath $logf -Append
while (((Get-Date) - $t0).TotalSeconds -lt $MaxSec) {
    Start-Sleep 5
    $n = Get-State
    if ($n.Mode -ne $s.Mode -or ($n.Log -ne $s.Log -and $n.Mode -ne 'fastboot')) {
        "$(Get-Date -Format HH:mm:ss) 变化：$($s.Mode) → $($n.Mode) $($n.T) $($n.Log)" | Tee-Object -FilePath $logf -Append
        exit 0
    }
}
"$(Get-Date -Format HH:mm:ss) 超时，无变化：$($s.Mode)" | Tee-Object -FilePath $logf -Append
