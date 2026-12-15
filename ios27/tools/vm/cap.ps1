param($Port,$Log,$Sec)
$end=(Get-Date).AddSeconds($Sec); $fs=[IO.File]::Open($Log,'Create','Write','ReadWrite'); $p=$null; $b=New-Object byte[] 65536
while((Get-Date) -lt $end){
  try{ if(-not $p){ $n=[IO.Ports.SerialPort]::GetPortNames(); if($n -notcontains $Port){Start-Sleep -Milliseconds 300; continue}; $p=New-Object IO.Ports.SerialPort $Port,115200; $p.DtrEnable=$true; $p.ReadBufferSize=1048576; $p.Open() }
    if($p.BytesToRead -gt 0){$c=$p.Read($b,0,$b.Length); $fs.Write($b,0,$c); $fs.Flush()} else {Start-Sleep -Milliseconds 20}
  }catch{ if($p){try{$p.Dispose()}catch{}}; $p=$null; Start-Sleep -Milliseconds 500 } }
if($p){$p.Dispose()}; $fs.Close()
