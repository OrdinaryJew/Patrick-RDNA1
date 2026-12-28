param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test40 *') { throw 'Expected isolated fixture' }
$runner="$PSScriptRoot\Comparison.ps1"
$folder=Join-Path $Root 'comparison-fixture'
$home37=Join-Path $Root 'Patrick\Prerelease-1.0.2\Test40'
$history=Join-Path $home37 'comparison40.csv'
$summary=Join-Path $folder 'test40-comparison.csv'
$detail=Join-Path $folder 'test40-pairs.csv'
. "$PSScriptRoot\..\test1\Storage.ps1"
Assert-PlainPath $history
Assert-PlainPath $folder
[void][IO.Directory]::CreateDirectory($home37)
[IO.File]::Delete($history)
$base=@('Generation=40','Trial=PatrickUnified','Scene=Driving','CaptureMode=Clean','ManualSeconds=180',
    'Compact40=True','ProfileGpu=False','CoarseGpu=False','Rgp=False','FrameGeneration=Off','PipelineReplay=Full',
    'LayoutsEnabled=True','LocalReuseRequested=True','DirectVertexRequested=False',
    'FullRate=True','ShadowCuts=False','CachePrefix=3edca40b7952','CacheGeneration=local-0123456789ab',
    ('Native='+('1'*40)),('RuntimeHash='+('2'*64)),('GeometryHash='+('A'*64)),('PCIndexHash='+('B'*64)),'PCIndexRows=7')
function Invoke-Drive40([string]$Arm,[string]$Case='Valid') {
    $isCandidate=($Arm -eq 'Candidate')
    $id=if ($isCandidate) { 'Manual01-100' } else { 'Manual01-200' }
    $part=Join-Path $folder $id
    [void][IO.Directory]::CreateDirectory($part)
    $profile=$base+@('Rendering40=Candidate','StoredReplay37=True',"Compute40=$Arm",'IndirectTrialRequested=True',"OptimizedComputeRequested=True",'Proof35=False')
    if ($Case -eq 'Geometry') { $profile=$profile -replace 'PCIndexRows=7','PCIndexRows=8' }
    if ($Case -eq 'Cache') { $profile=$profile -replace 'local-0123456789ab','local-0123456789ac' }
    if ($Case -eq 'NoCompact') { $profile=$profile -replace 'Compact40=True','Compact40=False' }
    if ($Case -eq 'Shadows') { $profile=$profile -replace 'ShadowCuts=False','ShadowCuts=True' }
    if ($Case -eq 'Compute') { $profile=$profile -replace 'OptimizedComputeRequested=True','OptimizedComputeRequested=False' }
    if ($Case -eq 'Proof') { $profile=$profile -replace 'Proof35=False','Proof35=True' }
    if ($Case -eq 'WrongArm') { $profile=$profile -replace 'Rendering40=Candidate','Rendering40=Control' }
    $profile | Set-Content -LiteralPath "$folder\active-profile.txt"
    $native=if ($Case -eq 'Size') { '1280x720' } else { '1920x1080' }
    @('Matched,FirstQueryPin,Internal,Output,FirstInternal',"True,True,1920x1080,1920x1080,$native") |
        Set-Content -LiteralPath "$folder\resolution.csv"
    $ended=($Case -ne 'Interrupted')
    @('Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status,Segment,Rows',"Clean,$ended,True,True,Complete,$id,1800") |
        Set-Content -LiteralPath "$folder\test40-capture.csv"
    if ($Case -in 'Extra','TwoDrives','ReusedId') {
        $other=if ($Case -eq 'ReusedId') { $id } else { 'Manual02-300' }
        $good=($Case -eq 'TwoDrives')
        $status=if ($good) { 'Complete' } else { 'Review workload coverage' }
        Add-Content -LiteralPath "$folder\test40-capture.csv" -Value "Clean,True,True,$good,$status,$other,1511"
    }
    $load=@('Window,Complete,Presents,mesh_items_per_frame')
    $timing=@('StartSecond,Complete,Frames,MeanFrameMs')
    $nativeRows=@('StartSecond,Complete,render27_draws_delta,indirect32_recorded_delta,indirect32_conflict_delta,MinHeadroomMiB,pso_builds_delta')
    foreach ($i in 0..17) {
        $sec=10*$i
        $demand=if ($Case -eq 'Unmatched') { 200 } elseif (!$isCandidate) { 100 }
            elseif ($i -eq 17) { 111 } else { 110 }
        $load+="$sec,True,100,$demand"
        $direct=[int]($Case -eq 'Residual')
        $offer=if ($isCandidate -or $Case -eq 'WrongArm') { 17 } else { 0 }
        $conflict=[int]($Case -eq 'Conflict')
        $compile=if ($Case -eq 'MissingCount') { '' } else { [int]($Case -eq 'Compiling' -and $i -eq 2) }
        $nativeRows+="$sec,True,$direct,$offer,$conflict,650.5,$compile"
        $ms=if (!$isCandidate) { 100 } elseif ($i -eq 0) { 80 } else { 97 }
        if ($Case -eq 'Duplicate' -and $i -eq 15) { $sec=0 }
        $n=100
        if ($Case -eq 'Weighted') {
            $n=if ($i -eq 0) { 120 } elseif ($i -eq 17) { 80 } else { 100 }
            $ms=if ($i -eq 17) { 160 } else { 88 }
        }
        if ($Case -eq 'Target') { $ms=90 }
        $timing+="$sec,True,$n,$ms"
    }
    $load | Set-Content -LiteralPath "$part\workload-windows.csv"
    $nativeRows | Set-Content -LiteralPath "$part\bottleneck-windows.csv"
    $timing[0] | Set-Content -LiteralPath "$part\frame-windows.csv"
    $timing[18..1] | Add-Content -LiteralPath "$part\frame-windows.csv"
    $qpc=$id.Split('-')[1]
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',"Start,Manual01,$qpc,10000000,180,2026-01-01T00:00:00Z") |
        Set-Content -LiteralPath "$folder\markers.csv"
    @('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
        'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$part\capture-clock.txt"
    $sig=if ($Case -eq 'Snapshot') { 'bbbbbbbbbbbbbbbb' } else { 'aaaaaaaaaaaaaaaa' }
    $bank="Active,7,$sig"
    @('Mode,Rows,Snapshot',$bank) | Set-Content "$folder\patrick-bank37.txt" -Encoding ASCII
    $result=if ($Case -eq 'Invalid') { 'Invalid' } elseif ($Case -eq 'NoLocal') { 'Live' }
        elseif ($Case -eq 'NoReference') { 'Empty' } else { 'Full' }
    $n=if ($result -eq 'Empty') { 0 } else { 96 }
    $time=if ($Case -eq 'UnmatchedOnly') { 1767225770001L } else { 1767225600123L }
    @('UtcMs,Mesh,Pixel,Sample,Result,Indices',"$time,45f081396c2c59ba,59b1ba494f18c894,Command,$result,$n") |
        Set-Content "$folder\patrick-replay37.txt" -Encoding ASCII
    $selection=if ($isCandidate) { 'Stored skip' } else { 'No receipts' }
    $hits=if ($isCandidate) { 1 } else { 0 }
    @('Segment,Arm,Capture,Evidence,StoredCommandSkips,DirectVertexCommandSkips',"$id,Candidate,Clean,$selection,$hits,0") |
        Set-Content "$folder\test40-gates.csv"
    @('RuntimeStatus','Observed') | Set-Content "$folder\test40-kernel-health.csv"
    $body=if ($isCandidate -and $Case -ne 'Identical') { 'b'*16 } else { 'a'*16 }
    $mixed=($Case -eq 'Ambiguous')
    @('Stage,Program,Variant,Selected,BothOutcomes,Body',"Compute,39f0e9aeb156a61c,0,True,$mixed,$body",
        'Compute,8bbcbda6008eaa37,2,True,False,7777777777777777') | Set-Content "$folder\test40-kernel-details.csv"
    @('Interval,Frames,P99ms,AtLeast100ms','All,1800,119.2,401','First,600,100,100') | Set-Content "$part\frame-summary.csv"
    & "$PSScriptRoot\ReplayDetails.ps1" -Output $folder
    & $runner -Output $folder
}
function Assert-DrivePair37 {
    $s=Import-Csv -LiteralPath $summary
    $p=@(Import-Csv -LiteralPath $detail)
    if ($s.ChangedPrograms -ne '1' -or $s.ComparedVariants -ne '2' -or $s.RecordedVertexOffers -ne '306' -or $s.SampledStoredSkips -ne '1' -or
        $s.CandidateMinHeadroomMiB -ne '650.5' -or $s.ControlP99ms -ne '119.2' -or $s.ControlAtLeast100ms -ne '401' -or
        $s.MatchedWindows -ne '17' -or $p.Count -ne 17 -or $s.FasterCandidateWindows -ne '17' -or
        [double]$s.FullDriveDeltaMs -ne 3.9444 -or $s.Target10Ms -ne 'Below 10 ms' -or
        [double]$s.MeanSavedMs -ne 4 -or [double]$s.MedianSavedMs -ne 3 -or
        $p[0].StartSecond -ne '0' -or [double]$p[0].SavedMs -ne 20 -or $p[16].StartSecond -ne '160' -or
        @(Import-Csv -LiteralPath $history).Count -ne 36) { throw 'Window pairing or signed savings incorrect' }
}
Invoke-Drive40 Candidate
if ([IO.File]::Exists($summary) -or @(Import-Csv -LiteralPath $history).Count -ne 18) { throw 'Expected a single arm' }
Invoke-Drive40 Control
Assert-DrivePair37
Invoke-Drive40 Candidate
Assert-DrivePair37
Invoke-Drive40 Control Extra
Assert-DrivePair37
if ((Import-Csv $summary).AdditionalExcludedCaptures -ne '1') { throw 'Did not record incomplete extra capture' }
Invoke-Drive40 Control Compiling
$s=Import-Csv $summary
if ($s.ControlPipelineBuilds -ne '1' -or $s.Target10Ms -ne 'Pipeline work observed. Repeat warm.') { throw 'Cold pipelines went unreported.' }
Invoke-Drive40 Control MissingCount
if ((Import-Csv $summary).Target10Ms -ne 'Pipeline counts unavailable') { throw 'Missing telemetry looked like zero builds.' }
Invoke-Drive40 Control
foreach ($case37 in 'NoCompact','TwoDrives','ReusedId','Interrupted','Duplicate','Residual','WrongArm','Conflict','Size','Shadows','Invalid','NoReference','Compute','Proof','Snapshot','Geometry','Cache') {
    Invoke-Drive40 Control $case37
    if ([IO.File]::Exists($summary) -or [IO.File]::Exists($detail)) { throw "Scored $case37 drive" }
    if ($case37 -in 'Snapshot','Geometry','Cache') { Invoke-Drive40 Candidate }
    Invoke-Drive40 Control
    Assert-DrivePair37
}
Invoke-Drive40 Candidate NoLocal
if ([IO.File]::Exists($summary)) { throw 'Scored a no-hit candidate.' }
Invoke-Drive40 Candidate UnmatchedOnly
$u=Import-Csv -LiteralPath $summary
if ($u.MeanSavedMs -or $u.Target10Ms -ne 'Missing matched command evidence' -or [IO.File]::Exists($detail)) {
    throw 'Attributed a matched difference without local commands in any matched window.'
}
Invoke-Drive40 Candidate Weighted
$mixed=Import-Csv -LiteralPath $summary
if ([double]$mixed.MeanSavedMs -ne 12 -or [double]$mixed.FullDriveDeltaMs -ne 8.8 -or
    $mixed.Target10Ms -notlike 'Only one*') { throw 'Full drive excluded difficult windows or used equal weights' }
foreach ($identical in 'Identical','Ambiguous') {
    Invoke-Drive40 Candidate $identical
    if ((Import-Csv -LiteralPath $summary).Target10Ms -ne 'Compute change unverified') { throw 'Claimed a gain without a changed shader body' }
}
Invoke-Drive40 Candidate Target
if ((Import-Csv -LiteralPath $summary).Target10Ms -notlike 'Reached on both*') { throw 'Target boundary excluded' }
Invoke-Drive40 Candidate Unmatched
$empty=Import-Csv -LiteralPath $summary
if ($empty.Target10Ms -ne 'Insufficient matches' -or $empty.MatchedWindows -ne '0' -or $empty.MeanSavedMs -or $empty.MedianSavedMs -or [IO.File]::Exists($detail)) {
    throw 'Unmatched workloads leaked a timing estimate'
}
$bad=@(Import-Csv -LiteralPath $history)
$bad[0].Window=$bad[1].Window
$bad | Export-Csv -LiteralPath $history -NoTypeInformation
Invoke-Drive40 Control
if ([IO.File]::Exists($summary)) { throw 'Accepted duplicate saved positions' }
[IO.File]::Delete($history)
Write-Host 'Verified Test 40 clean comparisons, matching limits, invalid captures and incompatible archives.'
