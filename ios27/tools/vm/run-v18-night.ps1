# v18 夜间无人测试（Claude 2026-12-09）。全部镜像带 fuxi-auto-fb + 看门狗 + 模拟触控，只在手机已在 fastboot 时启动。
# 任何一轮没回 fastboot 就停，后面全部不跑。结果追加到 bb-results.txt，摘要写 night-v18.txt。
param([Parameter(Mandatory)][string]$RunId)
$ErrorActionPreference = 'Stop'
$run = 'E:\DSH-Fuxi\ios27\claude\run-bb-ui.ps1'
$sum = 'E:\DSH-Fuxi\ios27\claude\night-v18.txt'
$plan = @(
    @{ Name = 'apps-a'; Args = @{ Apps = $true } },                                   # 开关应用延迟（日常配置：开基带、CommCenter 关）
    @{ Name = 'apps-b'; Args = @{ Apps = $true } },                                   # 再一轮看可重复性
    @{ Name = 'cc-boot'; Args = @{ Extra = @('fuxi-cc=1'); Bbfw = $true } }           # 开 CommCenter：看 BootModule 走真启动还是 Faking bootup
)
foreach ($p in $plan) {
    $a = $p.Args
    $out = & $run -RunId $RunId -Tag v18 -Name $p.Name @a 2>&1 | Out-String
    $tail = ($out -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' / '
    Add-Content -Path $sum -Encoding utf8 -Value "$(Get-Date -Format 'HH:mm') $($p.Name): $tail"
    if ($out -notmatch 'RESULT OK') { Add-Content -Path $sum -Encoding utf8 -Value "停止：$($p.Name) 没有 RESULT OK"; 'STOP'; exit 2 }
    $log = (Get-ChildItem 'E:\DSH-Fuxi\ios27\stage8-unified-v18' -Filter "bb-$($p.Name)-*-com.log" | Select-Object -Last 1).FullName
    $bbLines = Select-String -Path $log -Pattern 'Baseband state:|Faking bootup|Fake Boot|Bootup request|BootModule|Bootstrap (dynamic|global)|start stage|shouldBoot|assetSetId' | Select-Object -First 25 | ForEach-Object { '    ' + $_.Line.Substring(0, [Math]::Min(200, $_.Line.Length)) }
    if ($bbLines) { Add-Content -Path $sum -Encoding utf8 -Value $bbLines }
    $hangs = (Select-String -Path $log -Pattern '\[adreno recovery\] hang #\d+ us=' | Measure-Object).Count
    Add-Content -Path $sum -Encoding utf8 -Value "    GPU 卡死 $hangs 次"
}
'NIGHT DONE'
