param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test45 *') {
    throw 'Expected an isolated Test 45 fixture.'
}
$folder=Join-Path $Root 'discovery24'
$cache=Join-Path $folder 'local-abcdef123456'
$private=Join-Path $cache 'PatrickGeometry24'
[void][IO.Directory]::CreateDirectory($private)
$index=Join-Path $private 'patrick-discovery45.index'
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
    @('Generation=45','ProfileGpu=True','CoarseGpu=False',"CaptureMode=$mode",'CacheGeneration=local-abcdef123456',
        'Native=0123456789012345678901234567890123456789') | Set-Content "$out\active-profile.txt"
    @('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$segment,$mode,True,True,Complete") |
        Set-Content "$out\test45-capture.csv"
    @('Scene=Manual01','Marked=True','RequestedSeconds=180',"CaptureStartUTC=2026-01-0${Id}T00:00:00Z",
        "CaptureEndUTC=2026-01-0${Id}T00:03:00Z") | Set-Content "$dir\capture-clock.txt"
    return $out
}
$first=New-DiscoveryDrive24 1
$next=New-DiscoveryDrive24 2
@($header,"1767225600000,1,$hit","1767225600200,2,$hit",
    "1767225780000,3,$b,1,1,4096,64,1,18,$shape,$body,0,0,1,0,0","1767225805000,4,$b,1,1,4096,64") |
    Set-Content "$first\patrick-tiles23.txt" -Encoding Ascii
& $run -Cache $cache -Output $first
$seed=Import-Csv "$first\test45-discovery.csv"
if ($seed.Comparing -ne 'False' -or $seed.VisibleSamples -ne '2' -or $seed.DistinctBodies -ne '1' -or
    ![IO.File]::Exists($index)) { throw 'Drive history seeding or UTC exclusion failed.' }
@($header,"1767311999999,1,$hit","1767312000000,2,$hit","1767312090000,3,$hit",
    "1767312000002,4,$a,1,7,4096,64,1,18,$shape,$body,0,0,1,0,0",
    "1767312179999,5,$a,1,1,4096,64,1,18,$shape,0000000000000022,0,0,1,0,0",
    "1767312000004,6,$a,0,1,4096,64,1,18,$shape,$body,1,0,1,1,0",
    "1767312000005,7,$a,1,1,4096,64,0,18,$shape,$body,0,0,1,0,0",
    "1767312000006,8,$a,1,1,4096,64,1,18,$shape,$body,0,1,1,0,0",
    "1767312000007,9,$b,1,1,4096,64,1,18,$shape,$body,0,0,1,0,0",
    "1767312000008,10,$a,1,1,65536,64,1,18,$shape,-,0,0,1,0,0") |
    Set-Content "$next\patrick-tiles23.txt" -Encoding Ascii
$ranks="$folder\ranks.csv"
@('Line,Rank,Weight,LayoutStride,PositionOffset,Lookup','2,1,3,16,512,1','3,1,3,16,512,1','5,1,3,16,512,1',
    '6,9,1,16,512,5','7,0,0,32,512,0') | Set-Content $ranks -Encoding ASCII
& $run -Cache $cache -Output $next -RanksPath $ranks
$detail="$next\test45-reuse.csv"
$capacity="$next\test45-capacity.csv"
$single=Import-Csv $detail | Where-Object { $_.Mesh -eq '1122334455667788' -and $_.Scope -eq 'DirectSingle' }
$multi=Import-Csv $capacity | Where-Object Scope -eq 'DirectMulti'
$indirect=Import-Csv $capacity | Where-Object Scope -eq 'IndirectSingle'
if ($single.First90Samples -ne '3' -or $single.Last90Samples -ne '2' -or $single.Last90PatternSeenFirst90 -ne '2' -or
    $single.Last90BodySeenFirst90 -ne '1' -or $single.PriorPatternDifferentBody -ne '1' -or
    $single.PriorSameBody -ne '2' -or $single.PatternsWithDifferentBodies -ne '1' -or
    $multi.UnsampledGroups -ne '6' -or $multi.UnsampledLogicalBytes -ne '24576' -or $multi.InLaunchArchive -or
    $indirect.ArchiveChecked -ne '1' -or $indirect.WithinTop8 -ne '0' -or $indirect.WithinTop32 -ne '1' -or
    $indirect.ObservedMatchesBeyondTop2 -ne '1' -or $indirect.DistinctMatchedRanks -ne '1' -or
    $indirect.Top32768WithoutObservedMatch -ne '0' -or $indirect.ObservedMatchesOutsideArchive -ne '0' -or
    $single.DistinctArchiveRanks -ne '1' -or $single.Top32768WithoutObservedMatch -ne '3' -or
    $indirect.LookupReachable -ne '1' -or $indirect.ReachableObservedBeyondTop2 -ne '1' -or
    $indirect.ReachableProbeSum -ne '5' -or $single.IndirectSingleR16Checked -ne '0' -or
    $indirect.AtLeastTwoPriorObservations -ne '0' -or $indirect.AuthorizesReplay -ne 'False' -or
    $single.ArchiveChecked -ne '4' -or $single.WithinTop2 -ne '3' -or
    (Select-String -LiteralPath $detail,$capacity -Pattern $shape,$body -Quiet)) { throw "Rank, body or sample leakage $single $multi $indirect" }
$summary="$next\test45-discovery.csv"
$ranking="$next\test45-discovery-pairs.csv"
$r=Import-Csv $summary
$p=@(Import-Csv $ranking)
$leads=@(Import-Csv "$next\test45-candidates.csv")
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
if ((Import-Csv $capacity | Where-Object Scope -eq 'IndirectSingle').WithinTop32) { throw 'Missing ranks became observations.' }
if ((Get-FileHash -LiteralPath $summary).Hash -ne $result) { throw 'Repeated discovery shifted baseline.' }
& $run -Cache $cache -Output $first
'Marked=False' | Add-Content "$next\Manual01-2\capture-clock.txt"
& $run -Cache $cache -Output $next
if ([IO.File]::Exists($capacity) -or [IO.File]::Exists($detail) -or [IO.File]::Exists($summary) -or [IO.File]::Exists($ranking) -or (Get-FileHash -LiteralPath $index).Hash -ne $hash) {
    throw 'Stale or invalid capture changed history or left reports.'
}
# A T44 predecessor must match the package and retain its own bytes.
$legacy=Join-Path $private 'patrick-discovery44.index'
[IO.File]::Delete($index)
$pin='7a3f872ef305823d419f35069ebc9c25c4ea4d14'
(Get-Content "$first\active-profile.txt") -replace '^Native=.*$',"Native=$pin" | Set-Content "$first\active-profile.txt"
& $run -Cache $cache -Output $first
[IO.File]::Move($index,$legacy)
$before=(Get-FileHash $legacy).Hash
$next=New-DiscoveryDrive24 2
& $run -Cache $cache -Output $next
if ((Import-Csv $summary).PreviousSegment -ne 'Manual01-1' -or (Get-FileHash $legacy).Hash -ne $before) {
    throw 'T44 predecessor missing or modified.'
}
[IO.File]::Delete($index)
'corrupt' | Set-Content $legacy
& $run -Cache $cache -Output $next
if ((Import-Csv $summary).Comparing -ne 'False') { throw 'Damaged T44 history accepted.' }
Write-Host 'Test 45 discovery history, identity, time bounds, repetition and private fingerprints verified.'
