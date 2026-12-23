# One unattended test: boots an image, runs a list of steps over USB, sends REBOOT, decodes the screenshots.
# Steps, separated by ';', with x y in screen points (360 x 800):
#   at <sec after boot> | wait <sec> | shot <name> | tap <x> <y> | swipe <x0> <y0> <x1> <y1> [ms] | press <x> <y> [ms] | home
# 'home' is an up swipe starting just below the home bar: from the lock screen it unlocks, from an app it returns to the desktop.
# Needs a kernel with touch-cave2. A step's failure is reported and the REBOOT still goes out.
# -Attach skips the boot and uses the running system. -NoReboot leaves it running.
# A boot that fell through to boot_b is recalled and retried up to -Retries times.
# -NoArgCheck is for temp booting a daily image, which has no sheng-autoreset: the caller must tell it from boot_b by a measurement.
param([string]$Name, [string]$Steps, [int]$Timeout = 300, [switch]$Attach, [switch]$NoReboot, [int]$Retries = 2, [switch]$NoArgCheck, [switch]$Ios)
# -Ios: the author's iOS 17 kernel (15ec/f629 family). Gestures go through its INPUT verb ("INPUT op a b": op 1 = finger down/move
# to panel pixel a,b of 1080x2400, op 2 = lift, op 3 = button mask a, bit 0 home, bit 1 power); steps stay in 360x800 points.
$f = 'E:\DSH-Fuxi\tools\platform-tools\fastboot.exe'
$start = Get-Date; $stamp = $start.ToString('HHmmss')
$label = if ($Name) { $Name } else { 'attach' }
$out = "E:\DSH-Fuxi\logs\run-$label-$stamp.txt"; $ser = "E:\DSH-Fuxi\logs\com3-$label-$stamp.log"
New-Item -ItemType File -Force $out | Out-Null
function W([string]$s) { $line = ('{0,6:N1}s {1}' -f ((Get-Date) - $start).TotalSeconds, $s); Add-Content -Path $out -Value $line; Write-Output $line }
function Get-Crc([string]$text) {
  [long]$crc = 4294967295
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($text)) {
    $crc = $crc -bxor [long]$b
    for ($i = 0; $i -lt 8; $i++) { if ($crc -band 1) { $crc = ($crc -shr 1) -bxor 3988292384 } else { $crc = $crc -shr 1 } }
  }
  return ($crc -bxor 4294967295)
}
function Frame([string]$verb, [string]$session, [long]$seq) {
  $body = 'SXNU1 {0} {1:x8} {2}' -f $session, $seq, $verb
  return ('{0} {1:x8}' -f $body, (Get-Crc $body)) + "`n"
}
# touchAction clamps x at 30479 and scales it to 32767; y uses 20319. A grid of taps fits x_pt = raw * 360 / 30480.
# A kernel with the first touch-cave2 refuses raw x above 20319, which is 240 pt: it cannot reach the right-hand third.
$AxisX = 30480 / 360; $AxisY = 20320 / 800
function Hex-X([double]$v) { return '{0:x4}' -f [int][Math]::Min(30479, [Math]::Max(0, $v * $AxisX)) }
# The cave mirrors y (20319 - y), so its input runs from the screen's bottom. The user saw "up" swipes go down.
function Hex-Y([double]$v) { return '{0:x4}' -f [int][Math]::Min(20319, [Math]::Max(0, (800 - $v) * $AxisY)) }
if (-not $Attach) {
  $img = "E:\DSH-Fuxi\$Name.img"
  if (-not (Test-Path $img)) { W "no $img"; exit 1 }
  if (-not (& $f devices)) { W 'phone not in fastboot'; exit 1 }
  # -Ios: never switch slots (after the 11-15 reflash only slot a is known good; set_active b gave a Mi-logo loop).
  if (-not $Ios) { $null = cmd /c "`"$f`" set_active b 2>&1" }
  W "boot $Name"
  & $f boot $img 2>&1 | Select-Object -Last 1 | ForEach-Object { W "$_" }
}
$end = $start.AddSeconds($Timeout); $port = $null
while (-not $port -and (Get-Date) -lt $end) {
  if ([IO.Ports.SerialPort]::GetPortNames() -contains 'COM3') {
    try {
      $port = New-Object IO.Ports.SerialPort 'COM3', 115200, 'None', 8, 'One'
      $port.DtrEnable = $true; $port.ReadTimeout = 200; $port.WriteTimeout = 2000; $port.Open()
      W ('COM3 open after ' + [int]((Get-Date) - $start).TotalSeconds + ' s')
    } catch {
      # 12-02: say WHY open failed. Access denied = another program holds COM3 (name it);
      # 'not functioning' = phone-side USB is dead (early hang) -> give up after 60 s instead of waiting the whole timeout
      $port = $null; $msg = $_.Exception.InnerException.Message; if (-not $msg) { $msg = $_.Exception.Message }
      if ($msg -ne $script:lastErr) { W "COM3 open failed: $msg"; $script:lastErr = $msg; $script:errSince = Get-Date }
      if ($msg -match 'denied') {
        Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'ctl-run|SerialPort|COM3|putty|plink|teraterm' } |
          ForEach-Object { W "  possible holder pid $($_.ProcessId) $($_.Name): $($_.CommandLine.Substring(0,[Math]::Min(120,$_.CommandLine.Length)))" }
      }
      if ($msg -match 'not functioning' -and ((Get-Date) - $script:errSince).TotalSeconds -gt 60) { W "COM3 present but phone USB dead for 60 s: early hang"; exit 3 }
      Start-Sleep 1
    }
  } else { Start-Sleep 1 }
}
if (-not $port) { W "NO COM3 within $Timeout s (last error: $script:lastErr)"; exit 2 }
$script:buf = ''
function Pump([int]$ms) {
  $until = (Get-Date).AddMilliseconds($ms)
  while ((Get-Date) -lt $until) {
    $c = $port.ReadExisting()
    if ($c) { [IO.File]::AppendAllText($ser, $c); $script:buf += $c
      if ($script:buf.Length -gt 200000) { $script:buf = $script:buf.Substring($script:buf.Length - 4000) } }
    Start-Sleep -Milliseconds 50
  }
}
function Wait-Reply([string]$verb, [long]$seq, [int]$ms) {
  $until = (Get-Date).AddMilliseconds($ms)
  $pattern = 'SXNU1R \w{16} ' + ('{0:x8}' -f $seq) + ' ' + $verb + ' [^\r\n]*\n'
  while ((Get-Date) -lt $until) {
    $m = [regex]::Match($script:buf, $pattern)
    if ($m.Success) { $script:buf = $script:buf.Substring($m.Index + $m.Length); return $m.Value.Trim() }
    $c = $port.ReadExisting()
    # INPUT replies are polled without sleeping: Start-Sleep 3 sleeps ~16 ms in a background process on Windows 11 (12-18)
    if ($c) { [IO.File]::AppendAllText($ser, $c); $script:buf += $c } elseif ($verb -eq 'INPUT') { $null = [Threading.Thread]::Yield() } else { Start-Sleep -Milliseconds 3 }
  }
  return $null
}
$session = $null; [long]$seq = 0
function Say-Hello {
  for ($i = 1; $i -le 10 -and -not $script:session; $i++) {
    $port.Write((Frame 'HELLO' '0000000000000000' 0))
    $r = Wait-Reply 'HELLO' 0 4000
    if ($r -match 'session=(\w{16}) last_seq=(\w+)') { $script:session = $Matches[1]; $script:seq = [Convert]::ToInt64($Matches[2], 16) }
  }
  return [bool]$script:session
}
function Send-Gesture([string]$verb) {
  if (-not $script:session -and -not (Say-Hello)) { W 'HELLO never answered'; return }
  $script:seq++
  $port.Write((Frame $verb $script:session $script:seq))
  # A gesture is answered as SCREENSHOT, after it has been performed.
  $r = Wait-Reply 'SCREENSHOT' $script:seq 15000
  W ("  $verb -> " + $(if ($r -match 'state=ready') { 'ok' } elseif ($r) { $r } else { 'NO REPLY' }))
  # A refused frame does not advance the kernel's sequence, so the next one would be refused too.
  if (-not $r) { $script:session = $null }
}
function Send-Input([int]$op, [int]$a, [int]$b) {
  if (-not $script:session -and -not (Say-Hello)) { W 'HELLO never answered'; return $false }
  $script:seq++
  $port.Write((Frame ('INPUT {0:x2} {1:x4} {2:x4}' -f $op, $a, $b) $script:session $script:seq))
  $r = Wait-Reply 'INPUT' $script:seq 5000
  if ($r -notmatch ' OK ') { W "  INPUT $op $a $b -> $(if ($r) { $r } else { 'NO REPLY' })"; $script:session = $null; return $false }
  return $true
}
function PX([double]$v) { return [int][Math]::Min(1079, [Math]::Max(0, $v * 3)) }
function PY([double]$v) { return [int][Math]::Min(2399, [Math]::Max(0, $v * 3)) }
# 12-18 (Claude): drags move like a finger. Measured on this PC, Start-Sleep 16 slept a median 31 ms and the reply poll's
# Start-Sleep 3 another 15.5 ms (Windows' 15.6 ms timer), so drag points reached the phone at 20-30 Hz and uneven: the 120 Hz
# display had no new content for most refreshes of every drag and they counted as late frames. Now: a point every 1/120 s on a
# stopwatch, spun for (timeBeginPeriod(1) is ignored for a background process on Windows 11: Start-Sleep 3 still took 16 ms),
# the position taken from the time really elapsed. $env:FUXI_DRAG_OLD=1: the old way.
function Ios-Drag120([double]$x0, [double]$y0, [double]$x1, [double]$y1, [int]$ms) {
  $ok1 = (Send-Input 4 (PX $x0) (PY $y0)) | Select-Object -Last 1
  $ok2 = if ($ok1 -eq $true) { (Send-Input 6 $ms 0) | Select-Object -Last 1 } else { $false }
  $ok3 = if ($ok2 -eq $true) { (Send-Input 5 (PX $x1) (PY $y1)) | Select-Object -Last 1 } else { $false }
  if ($ok3 -eq $true) { Pump ($ms + 80) }
  W ('  drag120 {0},{1} -> {2},{3} {4} ms: {5}' -f $x0, $y0, $x1, $y1, $ms, $(if ($ok3 -eq $true) { 'ok' } else { 'FAILED' }))
}
function Ios-Drag([double]$x0, [double]$y0, [double]$x1, [double]$y1, [int]$ms) {
  if ($env:FUXI_DRAG_OLD) { Ios-DragOld $x0 $y0 $x1 $y1 $ms; return }
  $ok = Send-Input 1 (PX $x0) (PY $y0)
  $sw = [Diagnostics.Stopwatch]::StartNew(); $pts = 1; $gap = 0.0; $last = 0.0
  for ($i = 1; $ok; $i++) {
    $due = $i * 1000.0 / 120
    while ($sw.Elapsed.TotalMilliseconds -lt $due) { $null = [Threading.Thread]::Yield() }
    $t = [Math]::Min(1.0, $sw.Elapsed.TotalMilliseconds / $ms)
    $ok = Send-Input 1 (PX ($x0 + ($x1 - $x0) * $t)) (PY ($y0 + ($y1 - $y0) * $t)); $pts++
    $now = $sw.Elapsed.TotalMilliseconds; if ($now - $last -gt $gap) { $gap = $now - $last }; $last = $now
    if ($t -ge 1.0) { break }
  }
  $null = Send-Input 2 0 0
  W ('  drag {0},{1} -> {2},{3} {4} ms: {5}, {6} points in {7:N0} ms ({8:N0} Hz), longest gap {9:N1} ms' -f $x0, $y0, $x1, $y1, $ms,
     $(if ($ok) { 'ok' } else { 'FAILED' }), $pts, $last, (1000.0 * ($pts - 1) / [Math]::Max(1, $last)), $gap)
}
function Ios-DragOld([double]$x0, [double]$y0, [double]$x1, [double]$y1, [int]$ms) {
  $n = [Math]::Max(1, [int]($ms / 16))
  $ok = Send-Input 1 (PX $x0) (PY $y0)
  for ($i = 1; $i -le $n -and $ok; $i++) {
    Start-Sleep -Milliseconds ([int]($ms / $n))
    $ok = Send-Input 1 (PX ($x0 + ($x1 - $x0) * $i / $n)) (PY ($y0 + ($y1 - $y0) * $i / $n))
  }
  $null = Send-Input 2 0 0
  W ('  drag {0},{1} -> {2},{3} {4} ms: {5}' -f $x0, $y0, $x1, $y1, $ms, $(if ($ok) { 'ok' } else { 'FAILED' }))
}
function Take-Shot([string]$tag) {
  if (-not $script:session -and -not (Say-Hello)) { W 'HELLO never answered'; return }
  $script:seq++
  $port.Write((Frame 'SCREENSHOT' $script:session $script:seq))
  $meta = Wait-Reply 'SCREENSHOT' $script:seq 30000
  if ($meta -notmatch 'encoded=(\d+)') { W "  shot ${tag}: $meta"; $script:session = $null; return }
  $total = [int]$Matches[1]; $ms = New-Object IO.MemoryStream; $bad = $null; $lost = 0
  # Pipelined: keep up to $win SHOTNEXT requests in flight (each reply carries its offset, so order is checked).
  $win = if ($env:SHOT_WIN) { [int]$env:SHOT_WIN } else { 4 }  # 16 overruns the kernel's receive queue (2026-11-16)
  $sent = 0; $chunk = 0
  while ($ms.Length -lt $total) {
    $need = if ($chunk -gt 0) { [Math]::Ceiling(($total - $ms.Length) / $chunk) } else { 1 }
    $n = [int][Math]::Min($win, [Math]::Max(1, $need))
    $first = $script:seq + 1; $sb = New-Object Text.StringBuilder
    for ($k = 0; $k -lt $n; $k++) { $script:seq++; [void]$sb.Append((Frame 'SHOTNEXT' $script:session $script:seq)) }
    $port.Write($sb.ToString())
    # 2026-11-18: under a heavy log a whole window of requests can be lost (no reply ever comes). A lost request leaves the
    # kernel's offset where it was, so a fresh window with new sequence numbers continues the transfer. A reply whose offset
    # is ahead of ours means a reply was lost after the kernel advanced: that data is gone, the caller retakes the shot.
    for ($q = $first; $q -le $script:seq; $q++) {
      $r = Wait-Reply 'SHOTNEXT' $q 2500
      if (-not $r) { $lost++; if ($lost -gt 60) { $bad = "at $($ms.Length) of ${total}: $lost windows lost" }; break }
      if ($r -notmatch 'offset=(\d+) data=([0-9a-fA-F]+)') { $bad = "at $($ms.Length) of ${total} (seq $q): $r"; break }
      $off = [long]$Matches[1]; $hex = $Matches[2]
      if ($off -lt $ms.Length) { continue }
      if ($off -gt $ms.Length) { $bad = "gap at $($ms.Length) (reply offset $off) of ${total}"; break }
      if ($chunk -eq 0) { $chunk = $hex.Length / 2 }
      for ($i = 0; $i -lt $hex.Length; $i += 2) { $ms.WriteByte([Convert]::ToByte($hex.Substring($i, 2), 16)) }
      if ($ms.Length -ge $total) { break }
    }
    if ($bad) { break }
  }
  if ($bad) {
    W "  shot $tag stopped $bad"; $script:session = $null
    if ($script:shotRetry -lt 2) { $script:shotRetry++; W "  shot $tag retry $script:shotRetry"; Take-Shot $tag }
    $script:shotRetry = 0; return
  }
  $script:shotRetry = 0
  $base = "E:\DSH-Fuxi\logs\shot-$label-$stamp-$tag"
  [IO.File]::WriteAllBytes("$base.bin", $ms.ToArray()); [IO.File]::WriteAllText("$base.txt", $meta)
  W "  shot $tag $total bytes"
}
function Send-Reboot {
  # A fresh HELLO, so an earlier refused frame cannot leave REBOOT with a stale sequence.
  $script:session = $null
  if (-not (Say-Hello)) { W 'HELLO never answered, REBOOT not sent'; return }
  # Soon after boot the kernel answers state=nohook, because its reset hook is not installed yet (seen at 95 s; fine later).
  # The iOS kernel has a real REBOOT-FASTBOOT; the old iPad images went to fastboot on a plain REBOOT (sheng-autoreset).
  $rv = if ($Ios) { 'REBOOT-FASTBOOT' } else { 'REBOOT' }
  foreach ($try in 1..18) {
    $script:seq++; $port.Write((Frame $rv $script:session $script:seq))
    $r = Wait-Reply $rv $script:seq 4000
    W ('REBOOT reply: ' + $r)
    if ($r -notmatch 'nohook') { break }
    Pump 10000
    $script:session = $null
    if (-not (Say-Hello)) { W 'HELLO never answered'; return }
  }
  $t = Get-Date
  # 2026-11-17: a queued REBOOT-FASTBOOT can sit unexecuted until the next USB traffic arrives (it went through ~10 min later,
  # when another session sent HELLO + INPUT). So keep the port open and send a HELLO plus a no-op button frame (INPUT 3 0 0)
  # every 15 s, checking fastboot in between, for up to 6 minutes.
  $back = $false
  while (((Get-Date) - $t).TotalSeconds -lt 360) {
    if (& $f devices) { $back = $true; break }
    $com = [IO.Ports.SerialPort]::GetPortNames() -contains 'COM3'
    if ($com -and $port.IsOpen) {
      try { Pump 1000 } catch {}
      if (((Get-Date) - $t).TotalSeconds -gt 20) {
        try { $script:session = $null; if (Say-Hello) { $null = Send-Input 3 0 0 }; W '  reboot still pending: HELLO + no-op INPUT sent' } catch {}
        try { Pump 14000 } catch {}
      }
    } else { try { $port.Close() } catch {}; Start-Sleep 1 }
  }
  try { $port.Close() } catch {}
  if ($back) { W ('back in fastboot, ' + [int]((Get-Date) - $t).TotalSeconds + ' s after REBOOT') }
  if (-not $back) { W 'NOT back in fastboot' }
  if (-not $Ios) { $null = cmd /c "`"$f`" set_active b 2>&1" }
  $script:backOk = $back
}
# A Mi-logo hang falls through to boot_b, which also opens COM3. Only a kernel with touch-cave2 answers a TAP at all, even
# before its screenshot provider is registered, so a tap in the top-left corner tells the two apart. Reading boot-args from
# the log alone is not reliable: the line may not have arrived yet.
if (-not $Attach -and -not $Ios) {
  $cave = $false
  foreach ($try in 1..3) {
    $script:session = $null
    if (-not (Say-Hello)) { continue }
    $script:seq++
    $port.Write((Frame 'TAP-0000-0000' $script:session $script:seq))
    if (Wait-Reply 'SCREENSHOT' $script:seq 6000) { $cave = $true; break }
  }
  # The daily image now answers TAP too, so a reply is not enough. Only make-t50-auto images carry sheng-autoreset.
  if ($cave -and -not $NoArgCheck) {
    $argsUntil = (Get-Date).AddSeconds(60); $bootArgs = $null
    while (-not $bootArgs -and (Get-Date) -lt $argsUntil) {
      Pump 500
      if (Test-Path $ser) {
        $m = [regex]::Match([IO.File]::ReadAllText($ser), 'boot-args = (\S+)')
        if ($m.Success) { $bootArgs = $m.Groups[1].Value }
      }
    }
    if (-not $bootArgs) { W 'boot-args not seen within 60 s: cannot rule out a fallback' }
    elseif ($bootArgs -notmatch '^sheng-autoreset=') { W "first boot arg is $bootArgs"; $cave = $false }
  }
  if (-not $cave) { $script:session = $null }
  if (-not $cave) {
    W 'FALLBACK: this is boot_b, not the test image; the run does not count'
    $script:backOk = $false
    Send-Reboot
    if ($script:backOk -and $Retries -gt 0) {
      W "retrying, $Retries left"
      & $PSCommandPath -Name $Name -Steps $Steps -Timeout $Timeout -Retries ($Retries - 1)
      exit $LASTEXITCODE
    }
    exit 5
  }
}
foreach ($step in ($Steps -split ';')) {
  $a = @($step.Trim() -split '\s+'); if (-not $a[0]) { continue }
  W ("step: " + $step.Trim())
  switch ($a[0]) {
    'at'    { while (((Get-Date) - $start).TotalSeconds -lt [double]$a[1]) { Pump 300 } }
    'wait'  { Pump ([int]([double]$a[1] * 1000)) }
    'shot'  { Take-Shot $a[1] }
    # A capture without the 24 s transfer: the encoded size and CRC show whether the screen changed.
    'probe' {
      if (-not $script:session) { $null = Say-Hello }
      $script:seq++; $port.Write((Frame 'SCREENSHOT' $script:session $script:seq))
      $r = Wait-Reply 'SCREENSHOT' $script:seq 15000
      if ($r -match 'encoded=(\d+) crc32=(\w+)') { W ("  probe $($a[1]) encoded=$($Matches[1]) crc=$($Matches[2])") } else { W "  probe $($a[1]): $r"; $script:session = $null }
    }
    # Waits until the screen shows real content: the test pattern and boot logo encode far below the lock screen's 60 KB. Boot time varies by a minute.
    'ready' {
      $limit = (Get-Date).AddSeconds([double]$a[1]); $isReady = $false
      while (-not $isReady -and (Get-Date) -lt $limit) {
        if (-not $script:session) { $null = Say-Hello }
        $script:seq++; $port.Write((Frame 'SCREENSHOT' $script:session $script:seq))
        $r = Wait-Reply 'SCREENSHOT' $script:seq 15000
        if ($r -match 'encoded=(\d+)') { if ([int]$Matches[1] -gt 20000) { $isReady = $true } } else { $script:session = $null }
        if (-not $isReady) { Pump 3000 }
      }
      W ("  ready=$isReady after " + [int]((Get-Date) - $start).TotalSeconds + ' s')
    }
    # opentime tag x y secs: taps, then watches the screen CRC. first = the first change, last = the last change inside the window.
    'opentime' {
      if (-not $script:session) { $null = Say-Hello }
      $script:seq++; $port.Write((Frame 'SCREENSHOT' $script:session $script:seq))
      $r = Wait-Reply 'SCREENSHOT' $script:seq 15000
      $crc = if ($r -match 'crc32=(\w+)') { $Matches[1] } else { '' }
      $t0 = Get-Date
      Send-Gesture ('TAP-{0}-{1}' -f (Hex-X $a[2]), (Hex-Y $a[3]))
      $first = -1.0; $last = -1.0; $polls = 0
      while (((Get-Date) - $t0).TotalSeconds -lt [double]$a[4]) {
        $script:seq++; $port.Write((Frame 'SCREENSHOT' $script:session $script:seq))
        $r = Wait-Reply 'SCREENSHOT' $script:seq 15000
        $now = ((Get-Date) - $t0).TotalSeconds; $polls++
        if ($r -match 'crc32=(\w+)') {
          if ($Matches[1] -ne $crc) { $crc = $Matches[1]; if ($first -lt 0) { $first = $now }; $last = $now }
        } else { $script:session = $null; $null = Say-Hello }
      }
      W ('  open {0} first={1:0.00} last={2:0.00} polls={3}' -f $a[1], $first, $last, $polls)
    }
    { $Ios -and $_ -eq 'tap' }   { Ios-Drag $a[1] $a[2] $a[1] $a[2] 60; continue }
    { $Ios -and $_ -eq 'press' } { $d = if ($a.Count -gt 3) { [int]$a[3] } else { 800 }; Ios-Drag $a[1] $a[2] $a[1] $a[2] $d; continue }
    { $Ios -and $_ -eq 'swipe120' } { $d = if ($a.Count -gt 5) { [int]$a[5] } else { 200 }; Ios-Drag120 $a[1] $a[2] $a[3] $a[4] $d; continue }
    { $Ios -and $_ -eq 'swipe' } { $d = if ($a.Count -gt 5) { [int]$a[5] } else { 200 }; Ios-Drag $a[1] $a[2] $a[3] $a[4] $d; continue }
    { $Ios -and $_ -eq 'home' }  { Ios-Drag 180 795 180 450 200; continue }
    # handload file: uploads a recorded hand swipe list (trec.py); handplay k: replays gesture k (1-based), timed inside the kernel
    'handload' {
      $rows = @(Get-Content $a[1]); $script:hand = @($rows | Where-Object { $_ -like 'G *' -or $_ -like 'R *' }); $ok = (Send-Input 8 0 0) | Select-Object -Last 1; $np = 0
      foreach ($r in $rows) { if ($r -like 'P *' -and $ok -eq $true) { $q = $r -split ' '; $ok = (Send-Input 7 ([Convert]::ToInt32($q[1], 16)) ([Convert]::ToInt32($q[2], 16))) | Select-Object -Last 1; $np++ } }
      W ("  handload $np points, $($script:hand.Count) gestures: " + $(if ($ok -eq $true) { 'ok' } else { 'FAILED' })); continue
    }
    # handrun [n]: plays the whole recording (trec-run.py, 'R first last ms offset') n times on its own time line; every part is timed in the kernel
    'handrun' {
      $rep = if ($a.Count -gt 1) { [int]$a[1] } else { 1 }
      for ($z = 1; $z -le $rep; $z++) {
        $sw = [Diagnostics.Stopwatch]::StartNew(); $shift = 0; $late = @(); $bad = 0
        foreach ($g in $script:hand) {
          $q = $g -split ' '; $at = [double]$q[4] + $shift
          while ($sw.Elapsed.TotalMilliseconds -lt $at) { $c = $port.ReadExisting(); if ($c) { [IO.File]::AppendAllText($ser, $c); $script:buf += $c } else { $null = [Threading.Thread]::Yield() } }
          $lag = $sw.Elapsed.TotalMilliseconds - $at; $late += [int]$lag; if ($lag -gt 40) { $shift += $lag }
          if (((Send-Input 8 ([int]$q[1]) ([int]$q[2])) | Select-Object -Last 1) -ne $true) { $bad++ }
        }
        W ("  handrun $z/$rep parts $($script:hand.Count) failed $bad total $([int]$sw.Elapsed.TotalMilliseconds) ms, late ms: " + ($late -join ' ')); Pump 1500
      }
      continue
    }
    'handplay' {
      $q = $script:hand[([int]$a[1] - 1) % [Math]::Max(1, $script:hand.Count)] -split ' '
      $ok = (Send-Input 8 ([int]$q[1]) ([int]$q[2])) | Select-Object -Last 1; if ($ok -eq $true) { Pump ([int]$q[3] + 80) }
      W ("  handplay $($a[1]) points $($q[1])-$($q[2]) $($q[3]) ms: " + $(if ($ok -eq $true) { 'ok' } else { 'FAILED' })); continue
    }
    'input' { if (-not $script:session) { $null = Say-Hello }; $script:seq++; $port.Write((Frame ('INPUT {0} {1} {2}' -f $a[1], $a[2], $a[3]) $script:session $script:seq)); $r = Wait-Reply 'INPUT' $script:seq 5000; W "  input $($a[1]) $($a[2]) $($a[3]) -> $(if ($r) { $r } else { 'NO REPLY' })" }
    'key'   { $null = Send-Input 3 ([Convert]::ToInt32($a[1], 16)) 0; Start-Sleep -Milliseconds 150; $null = Send-Input 3 0 0; W "  key $($a[1])" }
    'cores' { Send-Gesture ('CPU-{0:x4}' -f [Convert]::ToInt32($a[1], 16)) }
    'tap'   { Send-Gesture ('TAP-{0}-{1}' -f (Hex-X $a[1]), (Hex-Y $a[2])) }
    'press' { $d = if ($a.Count -gt 3) { [int]$a[3] } else { 800 }; Send-Gesture ('SWP-{0}-{1}-{0}-{1}-{2:x4}' -f (Hex-X $a[1]), (Hex-Y $a[2]), $d) }
    'swipe' { $d = if ($a.Count -gt 5) { [int]$a[5] } else { 150 }; Send-Gesture ('SWP-{0}-{1}-{2}-{3}-{4:x4}' -f (Hex-X $a[1]), (Hex-Y $a[2]), (Hex-X $a[3]), (Hex-Y $a[4]), $d) }
    'home'  { Send-Gesture ('SWP-{0}-{1}-{0}-{2}-{3:x4}' -f (Hex-X 180), (Hex-Y 792), (Hex-Y 300), 150) }
    default { W "  unknown step $($a[0])" }
  }
}
Pump 500
if ($NoReboot) { try { $port.Close() } catch {} } else { Send-Reboot }
Get-ChildItem "E:\DSH-Fuxi\logs\shot-$label-$stamp-*.bin" -ErrorAction SilentlyContinue | ForEach-Object {
  $p = ($_.FullName -replace '\.bin$', '') -replace '\\', '/' -replace '^E:', '/mnt/e'
  wsl.exe -u root -- python3 -I /mnt/e/DSH-Fuxi/dump/wsl/decode-shot.py $p 2>&1 | ForEach-Object { W "  $_" }
}
if (Test-Path $ser) { Select-String -Path $ser -Pattern 'FUXI120S' | ForEach-Object { W ('  ' + $_.Line.Trim()) } }
W 'done'

