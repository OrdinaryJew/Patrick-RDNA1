param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$cache=Join-Path $Root 'highlight cache'
$dir=Join-Path $cache 'PatrickGeometry24'
$out=Join-Path $Root 'highlight evidence'
[void][IO.Directory]::CreateDirectory($dir)
[void][IO.Directory]::CreateDirectory($out)
$archive=Join-Path $dir 'pc-proof37.local'
$legacy=Join-Path $dir 'pc-proof35.local'
$image=Join-Path $dir 'patrick-highlight42.png'
$log=Join-Path $out 'patrick-visibility42.txt'
$check=Join-Path $PSScriptRoot 'Highlight42.ps1'
@('Generation=52','CaptureMode=Diagnostic','Static41=Candidate','Proof35=True','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
# Two synthetic triangles occupy slots 0 and 2. Six packed indices, nine drawn.
$source=[IO.MemoryStream]::new([Convert]::FromBase64String('CzA2dffhYmBgZYAANijdAMQiIAYTRAwmDwPFdz9Hl/UXXGZgYAQqYWRgBilkYNhvbGxsD9RtB8T2jECBWTMl7ZHFmCDa9wPF98PEmKHqkMVYGEbBKBgFo2AUjIJRMApGwWAHAA=='))
$inflate=[IO.Compression.DeflateStream]::new($source,[IO.Compression.CompressionMode]::Decompress)
$buffer=[IO.MemoryStream]::new()
try { $inflate.CopyTo($buffer); $bytes=$buffer.ToArray() }
finally { $buffer.Dispose(); $inflate.Dispose(); $source.Dispose() }
[IO.File]::WriteAllBytes($archive,$bytes)
$header='UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency'
$row='1798518194751,1,0000000000000011,0000000000000005,0000000000000006,1,Stored,d3708f765bf3dd73,9,57,300,100000000'
foreach ($candidate in $row.Replace('1,Stored','3,Stored'),$row.Replace('Stored','Late'),$row.Replace(',9,57',',6,57'),
    $row.Replace('d370','e370'),$row.Replace(',57,',',0,'),$row.Replace(',300,',',0,'),$row.Replace('100000000','0')) {
    @($header,$candidate) | Set-Content $log -Encoding ASCII
    & $check -Cache $cache -Output $out
    if (Test-Path $image) { throw 'Unconfirmed draw entered the preview.' }
}
@($header,$row,$row) | Set-Content $log -Encoding ASCII
& $check -Cache $cache -Output $out
if (Test-Path $image) { throw 'Ambiguous draw preview was accepted.' }
@($header,$row) | Set-Content $log -Encoding ASCII
[IO.File]::WriteAllBytes($legacy,$bytes)
& $check -Cache $cache -Output $out
if (Test-Path $image) { throw 'Duplicate stamp across two archives was accepted.' }
[IO.File]::Delete($legacy)
$bytes[82]=$bytes[82] -bxor 1
[IO.File]::WriteAllBytes($archive,$bytes)
$failed=$false
try { & $check -Cache $cache -Output $out } catch { $failed=$true }
if (!$failed -or (Test-Path $image)) { throw 'Corrupt page was accepted.' }
$bytes[82]=$bytes[82] -bxor 1
[IO.File]::WriteAllBytes($archive,$bytes)
& $check -Cache $cache -Output $out
$preview=[Drawing.Bitmap]::new($image)
try {
    if ($preview.Width -ne 960 -or $preview.Height -ne 636 -or $preview.GetPixel(400,225).G -lt 190 -or
        $preview.GetPixel(0,0).G -gt 50) { throw 'Projection failed.' }
} finally { $preview.Dispose() }
@($header,$row.Replace('1,Stored','2,Stored')) | Set-Content $log -Encoding ASCII
& $check -Cache $cache -Output $out
if (Get-ChildItem -LiteralPath $out -Filter '*.png' -Recurse) { throw 'Projection escaped the private cache.' }
Write-Host 'Verified local depth-passing draw projection, stamp checks, padded index count and ambiguous event rejection.'
