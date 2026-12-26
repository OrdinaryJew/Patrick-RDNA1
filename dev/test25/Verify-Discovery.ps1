param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test25 *') {
    throw 'Expected an isolated Test 25 fixture.'
}
$folder=Join-Path $Root 'discovery24'
$cache=Join-Path $folder 'local-abcdef123456'
$private=Join-Path $cache 'PatrickGeometry24'
[void][IO.Directory]::CreateDirectory($private)
$index=Join-Path $private 'patrick-discovery25.index'
$run=Join-Path $PSScriptRoot 'Discovery.ps1'
$header='UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source'
$a='1122334455667788,1122334455667789'
$b='1111111111111111,2222222222222222'
$shape='feedfeedfeedfeed'
$body='beefbeefbeefbeef'
$hit="$a,1,1,4096,64,1,18,$shape,$body,0,0,1,0,0"
function New-DiscoveryDrive24([int]$Id) {
    $segment="Manual01-$Id"
    $out=Join-Path $folder "report$Id"
    $dir=Join-Path $out $segment
    [void][IO.Directory]::CreateDirectory($dir)
    $mode=if ($Id -eq 1) { 'Diagnostic' } else { 'AMD Profile' }
    @('Generation=25','ProfileGpu=True','CoarseGpu=False',"CaptureMode=$mode",'CacheGeneration=local-abcdef123456',
        'Native=0123456789012345678901234567890123456789') | Set-Content "$out\active-profile.txt"
    @('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$segment,$mode,True,True,Complete") |
        Set-Content "$out\test25-capture.csv"
    @('Scene=Manual01','Marked=True','RequestedSeconds=180',"CaptureStartUTC=2026-01-0${Id}T00:00:00Z",
        "CaptureEndUTC=2026-01-0${Id}T00:03:00Z") | Set-Content "$dir\capture-clock.txt"
    return $out
}
$first=New-DiscoveryDrive24 1
$next=New-DiscoveryDrive24 2
@($header,"1767225600000,1,$hit","1767225600200,2,$hit",
    "1767225780000,3,$b,1,1,4096,64,1,18,$shape,$body,0,0,1,0,0") |
    Set-Content "$first\patrick-tiles23.txt" -Encoding Ascii
& $run -Cache $cache -Output $first
$seed=Import-Csv "$first\test25-discovery.csv"
if ($seed.Comparing -ne 'False' -or $seed.VisibleSamples -ne '2' -or $seed.DistinctBodies -ne '1' -or
    ![IO.File]::Exists($index)) { throw 'Drive history seeding or UTC exclusion failed.' }
@($header,"1767311999999,1,$hit","1767312000000,2,$hit","1767312000001,3,$hit",
    "1767312000002,4,$a,1,7,4096,64,1,18,$shape,$body,0,0,1,0,0",
    "1767312000003,5,$a,1,1,4096,64,1,18,$shape,0000000000000022,0,0,1,0,0",
    "1767312000004,6,$a,0,1,4096,64,1,18,$shape,$body,0,0,1,0,0",
    "1767312000005,7,$a,1,1,4096,64,0,18,$shape,$body,0,0,1,0,0",
    "1767312000006,8,$a,1,1,4096,64,1,18,$shape,$body,0,1,1,0,0",
    "1767312000007,9,$b,1,1,4096,64,1,18,$shape,$body,0,0,1,0,0",
    "1767312000008,10,$a,1,1,65536,64,1,18,$shape,-,0,0,1,0,0") |
    Set-Content "$next\patrick-tiles23.txt" -Encoding Ascii
& $run -Cache $cache -Output $next
$summary="$next\test25-discovery.csv"
$ranking="$next\test25-discovery-pairs.csv"
$r=Import-Csv $summary
$p=@(Import-Csv $ranking)
$leads=@(Import-Csv "$next\test25-candidates.csv")
if ($leads.Count -ne 2 -or ($leads | Where-Object Mesh -eq '1122334455667788').IndirectSingle -ne 1 -or
    ($leads | Where-Object AuthorizesReplay -ne 'False')) { throw 'Invalid indirect candidate attribution' }
if ($r.PreviousSegment -ne 'Manual01-1' -or $r.VisibleSamples -ne '8' -or $r.MismatchSamples -ne '1' -or
    $r.CompleteBodies -ne '7' -or $r.PriorShapeSamples -ne '4' -or $r.PriorShapeSameGroups -ne '3' -or
    $r.PriorBodySamples -ne '3' -or $r.PriorBodySameGroups -ne '2' -or $r.PriorBodySingleDirect -ne '2' -or
    $r.SharedBodies -ne '1' -or $r.SharedShapes -ne '1' -or $r.AuthorizesReplay -ne 'False' -or
    $p.Count -ne 2 -or $p[0].Mesh -ne $a.Split(',')[0] -or $p[1].PriorShapeSamples -ne '0' -or
    (Select-String -Path $summary,$ranking -Pattern $shape,$body -Quiet)) { throw 'Cross-drive separation or export failed.' }
$hash=(Get-FileHash -LiteralPath $index).Hash
$result=(Get-FileHash -LiteralPath $summary).Hash
& $run -Cache $cache -Output $next
if ((Get-FileHash -LiteralPath $summary).Hash -ne $result) { throw 'Repeated discovery shifted baseline.' }
& $run -Cache $cache -Output $first
'Marked=False' | Add-Content "$next\Manual01-2\capture-clock.txt"
& $run -Cache $cache -Output $next
if ([IO.File]::Exists($summary) -or [IO.File]::Exists($ranking) -or (Get-FileHash -LiteralPath $index).Hash -ne $hash) {
    throw 'Stale or invalid capture changed history or left reports.'
}
Write-Host 'Test 25 discovery history, identity, time bounds, repetition and private fingerprints verified.'
