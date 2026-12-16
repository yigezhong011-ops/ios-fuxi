# USB 截图（Claude 2026-12-11）：照上游 QcomXnuUsbDebug 的 scripts/screenshot.py + docs/control-and-screenshot.md 移植到 PowerShell。
# 在采集脚本已经打开的同一个串口上发 SXNU1 HELLO → SCREENSHOT → SHOTNEXT…，串口里夹着的普通日志照常写进 $Log。
# 应答行：SXNU1R <session16> <seq8> <VERB> <OK|ERR> k=v ... <crc8>。数据块最多 192 字节（hex），encoding=rgb 或 rle（[count,R,G,B]）。
# 整帧 CRC32 对上才写 PNG；不覆盖已有文件。
Add-Type -AssemblyName System.Drawing

function Get-ShotCrc([byte[]]$data, [int]$count) {
    if (-not ('FuxiCrc32' -as [type])) {
        Add-Type -TypeDefinition @'
public static class FuxiCrc32 {
    static readonly uint[] T = Make();
    static uint[] Make() { var t = new uint[256]; for (uint i = 0; i < 256; i++) { uint c = i; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1; t[i] = c; } return t; }
    public static uint Of(byte[] d, int n) { uint c = 0xFFFFFFFFu; for (int i = 0; i < n; i++) c = T[(c ^ d[i]) & 0xFF] ^ (c >> 8); return c ^ 0xFFFFFFFFu; }
    public static string Text(string s) { var b = System.Text.Encoding.ASCII.GetBytes(s); return Of(b, b.Length).ToString("x8"); }
    public static int Hex(string h, byte[] dst, int at) { for (int i = 0; i + 1 < h.Length; i += 2) dst[at++] = System.Convert.ToByte(h.Substring(i, 2), 16); return at; }
    // [count,R,G,B] runs -> RGB; null when a run is empty or overflows, or the total is short.
    public static byte[] Rle(byte[] d, int n, int raw) {
        var o = new byte[raw]; int p = 0;
        for (int i = 0; i + 3 < n; i += 4) { int c = d[i]; if (c == 0 || p + c * 3 > raw) return null; for (int k = 0; k < c; k++) { o[p++] = d[i + 1]; o[p++] = d[i + 2]; o[p++] = d[i + 3]; } }
        return p == raw ? o : null;
    }
    // RGB rows -> 24bpp BGR rows with the bitmap's stride.
    public static void ToBgr(byte[] rgb, int w, int h, System.IntPtr scan0, int stride) {
        var row = new byte[stride];
        for (int y = 0; y < h; y++) { int s = y * w * 3; for (int x = 0; x < w; x++) { row[x * 3] = rgb[s + x * 3 + 2]; row[x * 3 + 1] = rgb[s + x * 3 + 1]; row[x * 3 + 2] = rgb[s + x * 3]; }
            System.Runtime.InteropServices.Marshal.Copy(row, 0, new System.IntPtr(scan0.ToInt64() + (long)y * stride), stride); }
    }
}
'@
    }
    return [FuxiCrc32]::Of($data, $count)
}

function New-ShotFrame([string]$verb, [string]$session, [long]$seq) {
    [void](Get-ShotCrc ([byte[]]@()) 0)
    $body = 'SXNU1 {0} {1:x8} {2}' -f $session, $seq, $verb
    return ('{0} {1}' -f $body, [FuxiCrc32]::Text($body)) + "`n"
}

# 发一条命令，读到对应序号的应答行为止；期间收到的字节都写进日志。返回应答行（不含 crc）或 $null。
function Invoke-ShotRequest($sp, $sw, [string]$verb, [string]$session, [long]$seq, [int]$timeoutMs = 5000) {
    $sp.Write((New-ShotFrame $verb $session $seq))
    $want = 'SXNU1R \w{16} ' + $seq.ToString('x8') + ' ' + $verb + ' [^\r\n]*'
    $buf = New-Object byte[] 4096
    $text = ''
    $until = (Get-Date).AddMilliseconds($timeoutMs)
    while ((Get-Date) -lt $until) {
        try { $n = $sp.Read($buf, 0, $buf.Length) } catch [System.TimeoutException] { $n = 0 }
        if ($n -gt 0) {
            $chunk = [Text.Encoding]::ASCII.GetString($buf, 0, $n)
            if ($sw) { $sw.Write($chunk) }
            $text += $chunk
            if ($text -match $want) { return $Matches[0] }
            if ($text.Length -gt 65536) { $text = $text.Substring($text.Length - 4096) }
        }
    }
    return $null
}

function Get-ShotFields([string]$line) {
    $f = @{}
    $parts = $line.Trim().Split(' ')
    $f['_status'] = $parts[4]
    for ($i = 5; $i -lt $parts.Count - 1; $i++) { $kv = $parts[$i].Split('=', 2); if ($kv.Count -eq 2) { $f[$kv[0]] = $kv[1] } }
    return $f
}

# 在已打开的 $sp 上截一张图存成 $OutPng。返回一行中文结果。
function Invoke-UsbShot($sp, $sw, [string]$OutPng, [int]$TimeoutSeconds = 600) {
    if (Test-Path $OutPng) { return "截图：$OutPng 已存在，不覆盖" }
    $hello = Invoke-ShotRequest $sp $sw 'HELLO' '0000000000000000' 0
    if (-not $hello -or $hello -notmatch 'session=(\w{16}) last_seq=(\w+)') { return "截图：HELLO 没有应答" }
    $session = $Matches[1]; [long]$seq = [Convert]::ToInt64($Matches[2], 16) + 1
    $first = Invoke-ShotRequest $sp $sw 'SCREENSHOT' $session $seq 15000
    if (-not $first) { return "截图：SCREENSHOT 没有应答" }
    $f = Get-ShotFields $first
    if ($f['_status'] -ne 'OK' -or $f['state'] -ne 'ready') { return "截图：设备回答 $($f['_status']) state=$($f['state'])" }
    $w = [int]$f['width']; $h = [int]$f['height']; $raw = [int]$f['bytes']; $enc = [int]$f['encoded']
    $frame = [int]$f['frame']; $crc = [Convert]::ToUInt32($f['crc32'], 16); $encoding = $f['encoding']
    if ($raw -ne $w * $h * 3 -or $enc -le 0 -or $enc -gt $raw) { return "截图：元数据不对（$first）" }
    # 12-11 m1: SHOTNEXT moves ~2-3 blocks (192 B) a second, so a 6.5 MB home screen would take hours and starved the serial log; skip big frames.
    if ($enc -gt 96KB) { return "截图：画面编码 $enc 字节太大（上限 96 KB，约 2 分钟），跳过；画面是变化的，不是旧帧" }
    $data = New-Object byte[] $enc
    $got = 0
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ($got -lt $enc) {
        if ((Get-Date) -gt $deadline) { return "截图：超时，收到 $got / $enc 字节" }
        $seq++
        $r = Invoke-ShotRequest $sp $sw 'SHOTNEXT' $session $seq
        if (-not $r) { return "截图：SHOTNEXT 没有应答（$got / $enc）" }
        $g = Get-ShotFields $r
        if ($g['_status'] -ne 'OK' -or $g['state'] -ne 'data' -or [int]$g['frame'] -ne $frame -or [int]$g['offset'] -ne $got) {
            return "截图：数据块不对（$($g['_status']) state=$($g['state']) offset=$($g['offset']) 期望 $got）"
        }
        $hex = $g['data']
        if ($hex.Length -lt 2 -or $hex.Length -gt 384 -or $got + $hex.Length / 2 -gt $enc) { return "截图：数据块长度不对" }
        $got = [FuxiCrc32]::Hex($hex, $data, $got)
    }
    if ($encoding -eq 'rgb') { $rgb = $data }
    elseif ($encoding -eq 'rle') { $rgb = [FuxiCrc32]::Rle($data, $enc, $raw); if (-not $rgb) { return "截图：RLE 数据不对" } }
    else { return "截图：不认识的编码 $encoding" }
    if ((Get-ShotCrc $rgb $raw) -ne $crc) { return "截图：整帧 CRC 不对" }
    $bmp = New-Object Drawing.Bitmap $w, $h, ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $lock = $bmp.LockBits((New-Object Drawing.Rectangle 0, 0, $w, $h), [Drawing.Imaging.ImageLockMode]::WriteOnly, $bmp.PixelFormat)
    [FuxiCrc32]::ToBgr($rgb, $w, $h, $lock.Scan0, $lock.Stride)
    $bmp.UnlockBits($lock)
    $bmp.Save($OutPng, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    return "截图：$OutPng ${w}x${h} $encoding $enc 字节 crc $('{0:x8}' -f $crc)"
}

[void](Get-ShotCrc ([byte[]]@()) 0)   # load the helper type now
