[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test49 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'direct receipts'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-direct44.txt'
$dest=Join-Path $out 'test49-direct.csv'
$profile=Join-Path $out 'active-profile.txt'
$capture=Join-Path $out 'test49-capture.csv'
function Set-Arm44([string]$Mode) {
    @('Generation=49','Rendering49=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True',
        "CaptureMode=$Mode","ProfileGpu=$($Mode -ceq 'Diagnostic')") | Set-Content $profile
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,$Mode,True,True,True,Complete") | Set-Content $capture
}
function Get-Receipts44 {
    & "$PSScriptRoot\Direct.ps1" -Output $out
    $rows=@(Import-Csv -LiteralPath $dest)
    if ($rows.Count -ne 1 -or $rows[0].Segment -cne $id) { throw 'Unexpected direct segment' }
    $rows[0]
}
Set-Arm44 Diagnostic
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,Id,Status,Mesh,Pixel,Stride,Stamp,Online,Indices,Samples,Ticks,Hz'
$pair='7eefb872d56bb1d8,8c5512c9589ff899'
$original="1767225600000,12,0,Captured,$pair,152,0000000000000000,0,0,0,0,0"
$sent="1767225600001,13,1,Submitted,$pair,152,123456789abcdef0,1,6,0,0,0"
$ok="1767225600001,13,1,Verified,$pair,152,123456789abcdef0,1,6,27,29,1000"
$second="1767225779999,40,2,Submitted,$pair,152,123456789abcdef1,0,3,0,0,0"
$retired=$second.Replace('Submitted','Verified')
$late=$second.Replace('1767225779999,40,2','1767225780000,41,3')
@($head,$original,$sent,$second,$retired,$ok,$late,$late.Replace('Submitted','Verified')) | Set-Content $raw -Encoding ASCII
$x=Get-Receipts44
if ($x.ReceiptStatus -cne 'Sampled' -or $x.Captured -cne '1' -or $x.Submitted -cne '2' -or $x.Verified -cne '2' -or
    $x.Visible -cne '1' -or $x.VerifiedPrior -cne '1' -or $x.VerifiedOnline -cne '1' -or
    $x.TimedDraws -cne '1' -or [double]$x.MeanDrawUs -ne 29000 -or $x.SavedMs -or
    $x.VerifiedTriangleSlots -cne '3' -or $x.VerifiedPairs -cne '1') { throw 'Direct receipts failed time bounds, pairing or visibility' }
foreach ($other in $ok,$sent,$ok.Replace('13,1','14,1'),$ok.Replace('abcdef0','abcdef1'),$ok.Replace(',1,6,',',0,6,'),
    $ok.Replace('152','156'),$ok.Replace('d56b','d56c'),$ok.Replace('0001,13','0002,13'),$ok.Replace(',1,6,',',1,3,')) {
    @($head,$sent,$other,$second,$retired,$ok) | Set-Content $raw -Encoding ASCII
    $x=Get-Receipts44
    if ($x.Verified -cne '1' -or $x.Visible -cne '0' -or $x.Unmatched -cne '1') { throw 'Duplicate receipt did not isolate its ID' }
    if ($other -cne $ok -and $other -cne $sent) {
        @($head,$sent,$other) | Set-Content $raw -Encoding ASCII
        if ((Get-Receipts44).Verified -cne '0') { throw 'Mismatched identity confirmed a bypass' }
    }
}
@($head,$original,$sent,$second,$second.Replace('Submitted','Invalid')) | Set-Content $raw -Encoding ASCII
$x=Get-Receipts44
if ($x.Invalid -cne '1' -or $x.Unmatched -cne '1' -or $x.Verified -cne '0') { throw 'Unretired or invalid draw produced proof' }
@($head,$ok,$sent,$retired) | Set-Content $raw -Encoding ASCII
if ((Get-Receipts44).Verified -cne '0') { throw 'Orphan or reversed receipt produced proof' }
foreach ($bad in $sent.Replace(',1,6,',',1,7,'),$sent.Replace(',1,6,',',1,387,'),$sent.Replace(',0,0,0',',0,4,0'),
    $sent.Replace('152','19'),$ok.Replace(',27,',',18446744073709551616,'),$sent.Replace('13,1,','13,01,')) {
    @($head,$sent,$ok,$bad) | Set-Content $raw -Encoding ASCII
    $x=Get-Receipts44
    if ($x.ReceiptStatus -cne 'Invalid' -or $x.Verified) { throw 'Malformed receipt accepted' }
}
[IO.File]::WriteAllText($raw,"$head"+[char]10+$sent+[char]10+$ok)
if ((Get-Receipts44).ReceiptStatus -cne 'Invalid') { throw 'Truncated receipt accepted' }
[IO.File]::Delete($raw)
$x=Get-Receipts44
if ($x.ReceiptStatus -cne 'Missing' -or $x.Verified) { throw 'Missing file counted as zero' }
Set-Arm44 Clean
@($head,$second,$retired) | Set-Content $raw -Encoding ASCII
if ((Get-Receipts44).Verified -cne '1') { throw 'Verified Clean draw ignored' }
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,False,False,False,Incomplete") | Set-Content $capture
& "$PSScriptRoot\Direct.ps1" -Output $out
if ([IO.File]::Exists($dest)) { throw 'Incomplete run retained stale proof' }

# Prove the same receipt can be projected from its unique local page.
$cache=Join-Path $Root 'direct projection cache'
$dir=Join-Path $cache 'PatrickGeometry24'
[void][IO.Directory]::CreateDirectory($dir)
$archive=Join-Path $dir 'pc-proof37.local'
$image=Join-Path $dir 'patrick-direct44.png'
$source=[IO.MemoryStream]::new([Convert]::FromBase64String('CzA2dffhYmBgZYAANijdAMQiIAYTRAwmDwPFdz9Hl/UXXGZgYAQqYWRgBilkYNhvbGxsD9RtB8T2jECBWTMl7ZHFmCDa9wPF98PEmKHqkMVYGEbBKBgFo2AUjIJRMApGwWAHAA=='))
$inflate=[IO.Compression.DeflateStream]::new($source,[IO.Compression.CompressionMode]::Decompress)
$buffer=[IO.MemoryStream]::new()
try { $inflate.CopyTo($buffer); $bytes=$buffer.ToArray() }
finally { $buffer.Dispose(); $inflate.Dispose(); $source.Dispose() }
[IO.File]::WriteAllBytes($archive,$bytes)
Set-Arm44 Clean
$pair='0000000000000005,0000000000000006'
$send44="1767225600001,13,1,Submitted,$pair,20,d3708f765bf3dd73,0,9,0,0,0"
$end44="1767225600001,13,1,Verified,$pair,20,d3708f765bf3dd73,0,9,57,300,100000000"
foreach ($events in (,$end44),@($send44,$end44,$end44),@($send44.Replace(',20,',',24,'),$end44.Replace(',20,',',24,'))) {
    (@($head)+$events) | Set-Content $raw -Encoding ASCII
    & "$PSScriptRoot\Direct.ps1" -Output $out -Cache $cache
    if (Test-Path $image) { throw 'Ambiguous or wrong-stride direct draw generated an image' }
}
@($head,$send44,$end44) | Set-Content $raw -Encoding ASCII
& "$PSScriptRoot\Direct.ps1" -Output $out -Cache $cache
if (!(Test-Path $image) -or (Get-ChildItem -LiteralPath $out -Filter '*.png' -Recurse)) { throw 'Direct local projection missing or leaked' }
Write-Host 'Test 49 verified direct submission, retirement, visibility and private projection.'
