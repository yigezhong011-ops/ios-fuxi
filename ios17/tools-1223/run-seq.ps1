# run-seq.ps1 -Names a,b,a,b [-Until HH:mm] : interrupt test on each image in turn; stops at the first unhealthy round.
# 12-23: the user said a missing battery temperature is no reason to stop; a reading of 42 C or more, or under 30 %, still is.
param([Parameter(Mandatory)][string[]]$Names, [int]$Settle = 210, [string]$Until = '', [int]$SoakMin = 0)
foreach ($n in ($Names -join ',') -split ',') {
  if ($Until -and (Get-Date).AddMinutes(7) -gt [datetime]$Until) { "STOP time: no round fits before $Until"; break }
  $t0 = Get-Date
  $null = & "$PSScriptRoot\run-interrupt-test.ps1" -Name $n -Rounds 2 -Settle $Settle -SoakMin $SoakMin
  $r = Get-ChildItem "E:\DSH-Fuxi\logs\run-$n-*.txt" | Sort-Object LastWriteTime | Select-Object -Last 1
  $l = Get-ChildItem "E:\DSH-Fuxi\logs\com3-$n-*.log" | Sort-Object LastWriteTime | Select-Object -Last 1
  if (-not $l -or $r.LastWriteTime -lt $t0 -or $l.LastWriteTime -lt $t0) { "STOP $n : no serial log, phone not back"; break }
  $t = [IO.File]::ReadAllText($l.FullName, [Text.Encoding]::GetEncoding(28591)); $run = Get-Content $r.FullName -Raw
  $back = $run -match 'back in fastboot'; $panic = ([regex]::Matches($t, 'panic\(')).Count; $ufs = ([regex]::Matches($t, '(?i)ufs[^\r\n]*(error|fail|timeout)')).Count
  $bat = [regex]::Matches($t, 'fuxi battery: stage -?\d+ pct (\d+)[^\r\n]*?temp (-?\d+)')
  $temp = @($bat | ForEach-Object { [int]$_.Groups[2].Value }); $pct = @($bat | ForEach-Object { [int]$_.Groups[1].Value })
  "$(Get-Date -Format HH:mm:ss) $($l.Name) back=$back panic=$panic ufs=$ufs temp=$($temp -join '/') pct=$($pct -join '/')"
  if (-not $back -or $panic -or $ufs) { "STOP unhealthy"; break }
  if (@($temp | Where-Object { $_ -ge 4200 }).Count -or @($pct | Where-Object { $_ -lt 30 }).Count) { "STOP battery"; break }
  Start-Sleep 5
}

