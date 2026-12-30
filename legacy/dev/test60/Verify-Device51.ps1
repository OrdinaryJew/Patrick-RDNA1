param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'device stream'
[void][IO.Directory]::CreateDirectory($out)
$raw="$out\patrick-device51.txt"
$report="$out\test60-device.csv"
$model="$out\test60-device-models.csv"
$check="$PSScriptRoot\Device51.ps1"
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Status,Triangles,Moving,Indices,Positions,ExactPosition,Attributes,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped'
$pair='f5267481806849cf,61d47169dce53a3b'
$a="1767225600001,1,0000000000000001,$pair,64,9,12"
$b="1767225600002,2,0000000000000002,$pair,64,9,12"
$c="1767225600003,3,0000000000000003,$pair,64,9,12"
$past="1767225780000,4,0000000000000004,$pair,64,9,12"
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=1767225600000L}};Device=@{};Reference=@{}}
foreach ($ident in $a,$b,$c,$past) {
    $row="$ident,Prior,Scored,4,1,1,1,896,1,1,1,1,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,1,1,4,0,1,1,0,0,0,0".Split(',')
    $valid.Device[$row[2]]=$row
    $valid.Reference[$row[2]]=1
}
$valid.Device['0000000000000003'][11]='0'
$valid.Device['0000000000000003'][15]='0'
$good='Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0'
$miss='NoPacket,4,0,0,0,0,0,0,0,0,0,0,0,0,0'
@('InputId,Mesh,Pixel,Located,Sites,Queued',"0000000000000003,$pair,1,3,0") | Set-Content "$out\patrick-path51.txt" -Encoding ASCII
function Get-PatrickDeviceFixture51([string]$Second) {
    @($header,"$a,$good","$b,$Second","$c,$miss","$past,$good") | Set-Content $raw -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (Test-Path $report) { Import-Csv $report }
}
$score=Get-PatrickDeviceFixture51 $good
if ($valid.DeviceRows53.Count -ne 4 -or $valid.Receipts52.Count -ne 3 -or
    $valid.DeviceRows53['0000000000000003'][8] -cne 'NoPacket') { throw 'Lost unscored device evidence' }
if ($score.Samples -ne '3' -or $score.Complete -ne '2' -or $score.ExactStream -ne '0' -or
    $score.RepeatCenterModels -ne '1' -or $score.CenterQueueRejected -ne '1' -or
    $score.CompleteTriangles -ne '8' -or $score.BothComplete -ne '2' -or
    $score.AuthorizesReplay -ne 'False' -or $score.Skipped -ne '0' -or $score.SavedMs) {
    throw "GPU probe classification $score"
}
$score=Get-PatrickDeviceFixture51 'Scored,4,1,1,1,0,0,12,4,3,0,1,0,0,0'
if ($score.CpuOnly -ne '1' -or $score.RepeatModels -ne '0' -or $score.CenterAttributeFailed -ne '1') {
    throw 'Promoted different device attributes'
}
$score=Get-PatrickDeviceFixture51 'Scored,4,1,1,1,0,1,12,4,0,0,0,1,0,0'
if ($score.Complete -ne '2' -or $score.CompleteWithHits -ne '1' -or $score.CenterUnconfirmed -ne '1') {
    throw 'Counted offscreen geometry as covered'
}
$score=Get-PatrickDeviceFixture51 'Scored,4,1,1,0,0,1,12,4,0,0,0,0,0,0'
if ($score.Complete -ne '1' -or $valid.PartialGpu.Count -ne 1 -or
    $valid.PartialGpu['0000000000000002'] -cne '1') { throw 'Lost a GPU clipping receipt' }
foreach ($i in 1,2,3,4,5,6,10,12,13,14) {
    $bad=$good.Split(',')
    $bad[$i]=[string](1-[int]$bad[$i])
    if ((Get-PatrickDeviceFixture51 ($bad -join ',')) -or (Test-Path $model) -or $valid.ContainsKey('PartialGpu')) { throw "Accepted invalid GPU column $i" }
}
@($header,"$a,$good","$a,$good","$c,$miss","$past,$good") | Set-Content $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
if ((Test-Path $report) -or $valid.ContainsKey('DeviceRows53')) { throw 'Accepted duplicate GPU receipt' }
Write-Host 'Test 60 GPU mesh identity, comparisons, road probe misses and capture limits passed.'
