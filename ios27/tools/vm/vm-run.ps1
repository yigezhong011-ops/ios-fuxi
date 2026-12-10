# Run a local bash script inside the macOS VM (Claude 2026-12-10). The script goes in over stdin, untouched by PowerShell quoting.
param([Parameter(Mandatory, Position = 0)][string]$File, [Parameter(Position = 1)][string]$ArgLine = '')
$key = 'E:\DSH-Fuxi\keys\macvm_ed25519'
$kh = 'E:\DSH-Fuxi\keys\known_hosts'
$OutputEncoding = New-Object System.Text.UTF8Encoding $false
$body = ([IO.File]::ReadAllText($File) -replace "`r`n", "`n").TrimStart([char]0xFEFF)
$body | & ssh -i $key -o BatchMode=yes -o UserKnownHostsFile=$kh -o ConnectTimeout=15 -o ServerAliveInterval=30 -p 2222 zhong@127.0.0.1 "bash -s -- $ArgLine"
