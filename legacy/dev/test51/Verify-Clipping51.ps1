param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test51 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'clip verification'
[void][IO.Directory]::CreateDirectory($out)
$raw="$out\patrick-clip51.txt"
$report="$out\test51-clipping.csv"
$check="$PSScriptRoot\Clipping51.ps1"
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Projected,Faces,Visible,Hits,Mismatch,Center,Attributes,Moving,Skipped'
$pair='f5267481806849cf,61d47169dce53a3b,64,9,12'
$valid=@{Mode='Clean';Windows=@{'Manual01-100'=@{Start=1767225600000L}};Device=@{};Reference=@{};PartialGpu=@{}}
$identities=@{}
foreach ($i in 1..9) {
    $time=if ($i -eq 9) { 1767225780000L } else { 1767225600000L+$i }
    $key=$i.ToString('x16')
    $identity="$time,$i,$key,$pair"
    $identities[$i]=$identity
    $r="$identity,Prior,Scored,4,1,1,1,896,1,1,0,0,0,0,1,5,1,12,10,3,1,3,1,0,4095,4095,896,1,1,0,0,0,0,0,0,0,0".Split(',')
    if ($i -eq 3) { $r[20]='1' }
    if ($i -eq 8) { $r[15]='0' }
    if ($i -in 1,2,7,8,9) { $valid.PartialGpu[$key]=if ($i -eq 2) { '0' } else { '1' } }
    $valid.Device[$key]=$r
    $valid.Reference[$key]=[int]($i -eq 1)
}
$cpu='Cpu,Match,5,4,2,17,0,1,1,1,0'
$gpu='Gpu,Match,4,4,1,2,0,1,1,1,0'
# An original lower-center triangle can be absent when the projected
# polygon after clipping still covers that point. Record both tests.
$observations=@(
    "$($identities[1]),$cpu",
    "$($identities[1]),$gpu",
    "$($identities[2]),Cpu,Match,5,4,1,0,0,0,1,1,0",
    "$($identities[2]),Gpu,Match,5,4,1,4,0,1,0,1,0",
    "$($identities[3]),Cpu,Position,5,4,0,0,0,0,1,1,0",
    "$($identities[4]),Cpu,Boundary,5,4,0,0,0,0,1,1,0",
    "$($identities[5]),Cpu,Outside,5,4,0,0,0,0,1,1,0",
    "$($identities[6]),Cpu,Coverage,5,4,1,576,1,1,1,1,0",
    "$($identities[7]),$gpu",
    "$($identities[8]),Gpu,Match,5,4,1,7,0,1,1,0,0",
    "$($identities[9]),$gpu")
function Get-PatrickClipFixture51([string[]]$Rows) {
    (@($header)+$Rows) | Set-Content -LiteralPath $raw -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (Test-Path -LiteralPath $report) { Import-Csv -LiteralPath $report }
}
$scores=@(Get-PatrickClipFixture51 $observations)
$a=$scores | Where-Object Path -ceq 'Cpu'
$b=$scores | Where-Object Path -ceq 'Gpu'
if ($scores.Count -ne 2 -or $a.Samples -ne '6' -or $a.Match -ne '2' -or $a.Complete -ne '2' -or
    $a.CompleteWithHits -ne '1' -or $a.MatchWithHits -ne '1' -or $a.MatchCenter -ne '1' -or
    $a.Position -ne '1' -or $a.Boundary -ne '1' -or $a.Outside -ne '1' -or $a.Coverage -ne '1' -or
    $a.GridMismatch -ne '1' -or $a.ReferenceCenter -ne '1' -or $a.CompleteCenter -ne '1' -or
    $a.CompleteReferenceCenter -ne '1' -or $a.Skipped -ne '0' -or $a.AuthorizesReplay -ne 'False' -or
    $a.SavedMs -or $b.Samples -ne '4' -or $b.Match -ne '4' -or $b.MatchedMoving -ne '3' -or
    $b.Complete -ne '2' -or $b.CompleteWithHits -ne '2' -or $b.CompleteCenter -ne '2' -or
    $b.CompleteReferenceCenter -ne '1') { throw 'Clipped coverage, motion, path or timing mismatch' }
$valid.Mode='Diagnostic'
$good=$observations[0]
$s=Get-PatrickClipFixture51 @($good)
if ($s.Mode -ne 'Diagnostic' -or $s.Samples -ne '1') { throw 'One-path clip observation rejected' }
foreach ($case in '0:1767225600002','1:2','2:000000000000000a','3:0123456789abcdef','4:abcdef0123456789',
    '5:56','6:8','7:1','8:Both','9:Outside','9:Coverage','10:6','10:9','11:2','12:5','12:0','13:0',
    '13:578','14:1','15:2','16:0','17:0','18:1') {
    $bad=$good.Split(',')
    $idx,$value=$case.Split(':')
    $bad[[int]$idx]=$value
    if (Get-PatrickClipFixture51 @($observations[1],($bad -join ','))) { throw "Invalid clip column $case accepted" }
}
if (Get-PatrickClipFixture51 @("$($identities[3]),$gpu")) { throw 'Missing GPU receipt accepted' }
if (Get-PatrickClipFixture51 @("$($identities[2]),$gpu")) { throw 'Contradictory GPU attributes accepted' }
if (Get-PatrickClipFixture51 @($good,$good)) { throw 'Repeated clip path accepted' }
if (Get-PatrickClipFixture51 @($observations[10])) { throw 'Excluded capture edge scored' }
[IO.File]::WriteAllText($raw,($header+[Environment]::NewLine+$good))
& $check -Output $out -Validated51 $valid
if (Test-Path $report) { throw 'Truncated clip report accepted' }
[void](Get-PatrickClipFixture51 @($good))
[IO.File]::Delete($raw)
& $check -Output $out -Validated51 $valid
if (Test-Path $report) { throw 'Stale clipping report preserved' }
Write-Host 'Verified clipped triangles, separate CPU and GPU evidence, center counts, timestamps and duplicate rejection.'
