param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test36 *') { throw 'Expected isolated fixture' }
$runner="$PSScriptRoot\Comparison.ps1"
$folder=Join-Path $Root 'comparison-fixture'
$home36=Join-Path $Root 'Patrick\Prerelease-1.0.2\Test36'
$history=Join-Path $home36 'comparison36.csv'
$summary=Join-Path $folder 'test36-comparison.csv'
$detail=Join-Path $folder 'test36-pairs.csv'
. "$PSScriptRoot\..\test1\Storage.ps1"
Assert-PlainPath $history
Assert-PlainPath $folder
[void][IO.Directory]::CreateDirectory($home36)
[IO.File]::Delete($history)
$base=@('Generation=36','Trial=PatrickUnified','Scene=Driving','CaptureMode=Clean','ManualSeconds=180',
    'ProfileGpu=False','CoarseGpu=False','Rgp=False','FrameGeneration=Off','PipelineReplay=Full',
    'LayoutsEnabled=True','LocalReuseRequested=True','DirectVertexRequested=False','IndirectTrialRequested=False',
    'FullRate=True','ShadowCuts=False','CachePrefix=3edca40b7952','CacheGeneration=local-0123456789ab',
    ('Native='+('1'*40)),('RuntimeHash='+('2'*64)),('GeometryHash='+('A'*64)),('PCIndexHash='+('B'*64)),'PCIndexRows=7')
function Invoke-Drive36([string]$Arm,[string]$Case='Valid') {
    $isCandidate=($Arm -eq 'Candidate')
    $id=if ($isCandidate) { 'Manual01-100' } else { 'Manual01-200' }
    $part=Join-Path $folder $id
    [void][IO.Directory]::CreateDirectory($part)
    $profile=$base+@("Rendering36=$Arm","OptimizedComputeRequested=$isCandidate")
    if ($Case -eq 'Geometry') { $profile=$profile -replace 'PCIndexRows=7','PCIndexRows=8' }
    if ($Case -eq 'Cache') { $profile=$profile -replace 'local-0123456789ab','local-0123456789ac' }
    if ($Case -eq 'Shadows') { $profile=$profile -replace 'ShadowCuts=False','ShadowCuts=True' }
    $profile | Set-Content -LiteralPath "$folder\active-profile.txt"
    $native=if ($Case -eq 'Size') { '1280x720' } else { '1920x1080' }
    @('Matched,FirstQueryPin,Internal,Output,FirstInternal',"True,True,1920x1080,1920x1080,$native") |
        Set-Content -LiteralPath "$folder\resolution.csv"
    $ended=($Case -ne 'Interrupted')
    @('Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status,Segment,Rows',"Clean,$ended,True,True,Complete,$id,1800") |
        Set-Content -LiteralPath "$folder\test36-capture.csv"
    $load=@('Window,Complete,Presents,mesh_items_per_frame')
    $timing=@('StartSecond,Complete,Frames,MeanFrameMs')
    $nativeRows=@('StartSecond,Complete,render27_draws_delta,indirect32_recorded_delta,indirect32_conflict_delta')
    foreach ($i in 0..17) {
        $sec=10*$i
        $demand=if ($Case -eq 'Unmatched') { 200 } elseif (!$isCandidate) { 100 }
            elseif ($i -eq 17) { 111 } else { 110 }
        $load+="$sec,True,100,$demand"
        $direct=[int]($Case -eq 'Residual')
        $nativeRows+="$sec,True,$direct,0,0"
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
    & $runner -Output $folder
}
function Assert-DrivePair36 {
    $s=Import-Csv -LiteralPath $summary
    $p=@(Import-Csv -LiteralPath $detail)
    if ($s.MatchedWindows -ne '17' -or $p.Count -ne 17 -or $s.FasterCandidateWindows -ne '17' -or
        [double]$s.FullDriveDeltaMs -ne 3.9444 -or $s.Target10Ms -ne 'Below 10 ms' -or
        [double]$s.MeanSavedMs -ne 4 -or [double]$s.MedianSavedMs -ne 3 -or
        $p[0].StartSecond -ne '0' -or [double]$p[0].SavedMs -ne 20 -or $p[16].StartSecond -ne '160' -or
        @(Import-Csv -LiteralPath $history).Count -ne 36) { throw 'Window pairing or signed savings incorrect' }
}
Invoke-Drive36 Candidate
if ([IO.File]::Exists($summary) -or @(Import-Csv -LiteralPath $history).Count -ne 18) { throw 'Expected a single arm' }
Invoke-Drive36 Control
Assert-DrivePair36
Invoke-Drive36 Candidate
Assert-DrivePair36
foreach ($case36 in 'Interrupted','Duplicate','Residual','Size','Shadows','Geometry','Cache') {
    Invoke-Drive36 Control $case36
    if ([IO.File]::Exists($summary) -or [IO.File]::Exists($detail)) { throw "Scored $case36 drive" }
    if ($case36 -in 'Geometry','Cache') { Invoke-Drive36 Candidate }
    Invoke-Drive36 Control
    Assert-DrivePair36
}
Invoke-Drive36 Candidate Weighted
$mixed=Import-Csv -LiteralPath $summary
if ([double]$mixed.MeanSavedMs -ne 12 -or [double]$mixed.FullDriveDeltaMs -ne 8.8 -or
    $mixed.Target10Ms -notlike 'Only one*') { throw 'Full drive excluded difficult windows or used equal weights' }
Invoke-Drive36 Candidate Target
if ((Import-Csv -LiteralPath $summary).Target10Ms -notlike 'Reached on both*') { throw 'Target boundary excluded' }
Invoke-Drive36 Candidate Unmatched
$empty=Import-Csv -LiteralPath $summary
if ($empty.Target10Ms -ne 'Insufficient matches' -or $empty.MatchedWindows -ne '0' -or $empty.MeanSavedMs -or $empty.MedianSavedMs -or [IO.File]::Exists($detail)) {
    throw 'Unmatched workloads leaked a timing estimate'
}
$bad=@(Import-Csv -LiteralPath $history)
$bad[0].Window=$bad[1].Window
$bad | Export-Csv -LiteralPath $history -NoTypeInformation
Invoke-Drive36 Control
if ([IO.File]::Exists($summary)) { throw 'Accepted duplicate saved positions' }
[IO.File]::Delete($history)
Write-Host 'Verified Test 36 clean comparisons, matching limits, invalid captures and incompatible archives.'
