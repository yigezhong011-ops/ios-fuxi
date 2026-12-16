# ADSP 55 s 卡顿二分（Claude 2026-12-09）：不开基带，adsp-stop=<N> 让 ADSP 线程停在第 N 阶段（cc55836）。
# 阶段：4 SMP2P 分配后、挂中断前；5 挂 IPCC/RSC 中断并敲门铃后；6 AOSS QMP load_state 后；7 RPMh 投票后。
# 判定：串口有没有越过 57 s（出现 t>=65s 的 snap-io 行）。每轮 auto-fb=150，没回 fastboot 就停。
param([Parameter(Mandatory)][string]$RunId, [string]$Tag = 'v14', [int[]]$Stages = @(4, 5, 6, 7))
$dir = "E:\DSH-Fuxi\ios27\stage8-unified-$Tag"
foreach ($n in $Stages) {
    $name = "adspstop$n"
    $argv = @('-I', '/mnt/e/DSH-Fuxi/tools/prep-boot-img.py', '--run-id', $RunId, '--out-dir', "/mnt/e/DSH-Fuxi/ios27/stage8-unified-$Tag",
        '--out-name', "boot-$Tag-$name.img", '--tmp-tag', "$Tag-$name",
        '--extra-args', 'fuxi-no-appleid-fix=1', "adsp-stop=$n", 'fuxi-auto-fb=150', '--drop-args', 'bluetooth=1', 'wifi-aj=1')
    $prep = wsl -e python3 @argv 2>&1
    if (-not ($prep -match '6-POINT CHECK: PASS')) { "prep failed $name"; break }
    $log = "$dir\$name-$(Get-Date -Format HHmmss)-com.log"
    $r = & 'E:\DSH-Fuxi\ios27\claude\test-boot.ps1' -BootImage "$dir\boot-$Tag-$name.img" -LogPath $log
    $ok = ($r -join "`n") -match 'RESULT OK'
    $last = (Select-String -Path $log -Pattern 'snap-io t=(\d+)s' | Select-Object -Last 1).Matches[0].Groups[1].Value
    $adsp = (Select-String -Path $log -Pattern '\[fuxi-adsp\]' | Select-Object -Last 1).Line
    "adsp-stop=$n : last snap-io t=${last}s, return=$(if($ok){'OK'}else{'ALERT'}) | $adsp"
    Add-Content -Path "$dir\adsp-bisect.txt" -Encoding utf8 -Value "adsp-stop=$n last=${last}s return=$(if($ok){'OK'}else{'ALERT'}) $log | $adsp"
    if (-not $ok) { 'STOP: phone did not return to fastboot'; break }
}
