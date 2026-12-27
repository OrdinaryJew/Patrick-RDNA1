[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test34 *') { throw 'Expected isolated fixture' }
$testRoot=Join-Path $Root 'Patrick\Prerelease-1.0.2\Test34'
[void][IO.Directory]::CreateDirectory($testRoot)
$history=Join-Path $testRoot 'workload34.csv'
if ([IO.File]::Exists($history)) { Remove-Item -LiteralPath $history -Force }
$folder=Join-Path $Root 'match24'
$segment='Manual01-100'
$part=Join-Path $folder $segment
[void][IO.Directory]::CreateDirectory($part)
$runner="$PSScriptRoot\Workload.ps1"
$report="$folder\test34-workload.csv"
$detail="$folder\test34-workload-pairs.csv"
$ref=@(Import-Csv -LiteralPath "$PSScriptRoot\clean-reference.csv")
@('Generation=34','Trial=PatrickUnified','Scene=Driving','CaptureMode=Clean','ProfileGpu=False',
    'CoarseGpu=False','ManualSeconds=180','FrameGeneration=Off','Rgp=False','PipelineReplay=Full',
     'LayoutsEnabled=True','TopologyRequested=False','LocalReuseRequested=True','DirectVertexRequested=True','IndirectTrialRequested=True','ComputeBaseline=Test32','OptimizedComputeRequested=False','CacheGeneration=local-0123456789ab',
    ('GeometryHash='+('A'*64)),('PCIndexHash='+('B'*64)),'PCIndexRows=7',('Native='+('1'*40)),('RuntimeHash='+('2'*64))) | Set-Content -LiteralPath "$folder\active-profile.txt"
@('Matched,FirstQueryPin,Internal,Output,FirstInternal','True,True,1920x1080,1920x1080,1920x1080') |
    Set-Content -LiteralPath "$folder\resolution.csv"
@('Mode,ManualComplete,BenchmarkEligible,Status,Segment,Rows',"Clean,True,True,Complete,$segment,2039") |
    Set-Content -LiteralPath "$folder\test34-capture.csv"
$loadRows=@(foreach ($r in $ref) {
    [pscustomobject]@{
        Window=$r.Window; Complete='True'; Presents=$r.Frames
        mesh_items_per_frame=$r.mesh_items_per_frame; mesh_batches_per_frame=$r.mesh_batches_per_frame
        mesh_indexed_draws_per_frame=$r.mesh_indexed_draws_per_frame
    }
})
$ref | Sort-Object {[int]$_.Window} -Descending | ForEach-Object {
    [pscustomobject]@{
        StartSecond=$_.Window; Complete='True'; Frames=$_.Frames
        MeanFrameMs=$_.MeanFrameMs; AtLeast100ms=$_.AtLeast100ms
    }
} | Export-Csv -LiteralPath "$part\frame-windows.csv" -NoTypeInformation
$windows=@('StartSecond,Complete,render27_draws_delta,indirect32_recorded_delta,indirect32_conflict_delta')+@(0..17 | ForEach-Object { "$($_*10),True,0,0,0" })
($windows -replace ',True,0,0,0$',',True,1,2,0') | Set-Content "$part\bottleneck-windows.csv"
function Invoke-MatchFixture {
    $loadRows | Export-Csv -LiteralPath "$part\workload-windows.csv" -NoTypeInformation
    & $runner -Output $folder
}
Invoke-MatchFixture
$full=Import-Csv -LiteralPath $report
$pairs=@(Import-Csv -LiteralPath $detail)
if ($pairs.Count -ne 18 -or $full.MatchedWindows -ne 18 -or $full.CoveragePct -ne 100 -or
    $full.T34Frames -ne 2039 -or [math]::Abs([double]$full.T25MeanMs - 88.2553) -gt 0.0001 -or
    [double]$full.DeltaMs -ne 0 -or @($pairs | Where-Object { $_.T34Second -ne $_.T25Second }).Count) {
    throw 'Clean self-comparison must recover the frame-weighted baseline in any row order'
}
$compare="$folder\test34-direct-comparison.csv"
$comparePairs="$folder\test34-direct-pairs.csv"
if ((Test-Path $compare) -or @(Import-Csv $history).Count -ne 18) { throw 'First arm requires another capture' }
$base=Get-Content "$folder\active-profile.txt"
$receipt=Get-Content "$folder\test34-capture.csv"
$control=Join-Path $folder 'Manual01-200'
[void][IO.Directory]::CreateDirectory($control)
$windows | Set-Content "$control\bottleneck-windows.csv"
# A change in batch count is an outcome, not a reason to reject the comparison.
$loadRows | ForEach-Object {
    [pscustomobject]@{Window=$_.Window; Complete=$_.Complete; Presents=$_.Presents
        mesh_items_per_frame=$_.mesh_items_per_frame; mesh_batches_per_frame=([double]$_.mesh_batches_per_frame*1.4)
        mesh_indexed_draws_per_frame=$_.mesh_indexed_draws_per_frame}
} | Export-Csv "$control\workload-windows.csv" -NoTypeInformation
$ref | ForEach-Object {
    [pscustomobject]@{StartSecond=$_.Window; Complete='True'; Frames=$_.Frames;
        MeanFrameMs=([double]$_.MeanFrameMs+3).ToString([Globalization.CultureInfo]::InvariantCulture)
        AtLeast100ms=$_.AtLeast100ms}
} | Export-Csv "$control\frame-windows.csv" -NoTypeInformation
function Invoke-ControlFixture {
    ($base -replace 'DirectVertexRequested=True','DirectVertexRequested=False' -replace 'IndirectTrialRequested=True','IndirectTrialRequested=False') | Set-Content "$folder\active-profile.txt"
    ($receipt -replace 'Manual01-100','Manual01-200') | Set-Content "$folder\test34-capture.csv"
    & $runner -Output $folder
}
function Invoke-CleanFixture {
    $base | Set-Content "$folder\active-profile.txt"
    $receipt | Set-Content "$folder\test34-capture.csv"
    Invoke-MatchFixture
}
function Assert-ComparisonFixture {
    $ab=Import-Csv $compare
    if ($ab.DirectOffVerified -ne 'True' -or $ab.ConditionalTrials -ne '36' -or $ab.DirectOnCommands -ne '18' -or
        $ab.CleanSegment -ne 'Manual01-100' -or $ab.DirectOffSegment -ne 'Manual01-200' -or
        $ab.CleanFrames -ne '2039' -or $ab.DirectOffFrames -ne '2039' -or $ab.MatchedWindows -ne '18' -or
        $ab.FasterCleanWindows -ne '18' -or [double]$ab.EstimatedSavedMs -ne 3 -or
        [double]$ab.MedianPairedSavedMs -ne 3 -or [double]$ab.DeltaMs -ne -3 -or @(Import-Csv $comparePairs).Count -ne 18 -or
        @(Import-Csv $history).Count -ne 36) { throw 'A/B labels, window matching or savings sign incorrect' }
}
Invoke-ControlFixture
Assert-ComparisonFixture
if (Test-Path $report) { throw 'Direct Off must never be compared to historical Clean' }
Remove-Item $history
Invoke-ControlFixture
if ((Test-Path $compare) -or (Test-Path $comparePairs)) { throw 'Stale Direct Off comparison' }
Invoke-CleanFixture
Assert-ComparisonFixture
foreach ($invalid in '0,True,1,0,0','0,True,0,1,0','0,True,0,0,1') {
    $windows[1]=$invalid
    $windows | Set-Content "$control\bottleneck-windows.csv"
    Invoke-ControlFixture
    if (Test-Path $compare) { throw 'Direct Off with residual commands or conflict was scored.' }
}
$windows[1]='0,True,-1,0,0'
$windows | Set-Content "$control\bottleneck-windows.csv"
Invoke-ControlFixture
if (Test-Path $compare) { throw 'Invalid draw count produced a comparison' }
$windows[1]='0,True,0,0,0'
$windows | Set-Content "$control\bottleneck-windows.csv"
Invoke-ControlFixture
Assert-ComparisonFixture
# Both enabled paths must still be present in the saved counterpart.
foreach ($column in 'DirectCommands','ConditionalTrials') {
    $edited=@(Import-Csv $history)
    foreach ($row in $edited) { $row.$column='0' }
    $edited | Export-Csv $history -NoTypeInformation
    Invoke-ControlFixture
    if (Test-Path $compare) { throw "Accepted a saved clean drive with no $column" }
    Invoke-CleanFixture
    Assert-ComparisonFixture
}
# A different binary or game cache invalidates the control.
foreach ($change in 'Native','RuntimeHash','CacheGeneration','GeometryHash','PCIndexHash','PCIndexRows') {
    (Import-Csv $history) | ForEach-Object {
        $_.$change='changed'
        $_
    } | Export-Csv $history -NoTypeInformation
    Invoke-CleanFixture
    if ((Test-Path $compare) -or @(Import-Csv $history).Count -ne 18) { throw "Compared different $change" }
    Invoke-ControlFixture
    Assert-ComparisonFixture
}
# Refuse a damaged control with duplicate positions.
$broken=@(Import-Csv $history)
$broken[0].Window=$broken[1].Window
$broken | Export-Csv $history -NoTypeInformation
Invoke-CleanFixture
if ((Test-Path $compare) -or (Test-Path $comparePairs)) { throw 'Duplicate control position accepted' }
Remove-Item $history
foreach ($row in $loadRows) { $row.mesh_indexed_draws_per_frame='1' }
Invoke-MatchFixture
$none=Import-Csv -LiteralPath $report
if ($none.MatchedWindows -ne 0 -or $none.T25MeanMs -or (Test-Path -LiteralPath $detail)) {
    throw 'Unmatched workloads must report zero coverage without stale timings'
}
# At 20 seconds the reference has exactly one admissible match.
foreach ($key in 'mesh_items_per_frame','mesh_batches_per_frame','mesh_indexed_draws_per_frame') {
    $loadRows[0].$key=$ref[2].$key
    $loadRows[1].$key=$ref[2].$key
}
Invoke-MatchFixture
$pairs=@(Import-Csv -LiteralPath $detail)
if ($pairs.Count -ne 1 -or $pairs[0].T25Second -ne 20 -or $pairs[0].T34Second -ne 0) {
    throw 'Duplicate workloads must compete for one baseline window with deterministic tie breaking'
}
$loadRows[1].Complete='False'
Invoke-MatchFixture
if ((Test-Path -LiteralPath $report) -or (Test-Path -LiteralPath $detail)) {
    throw 'Incomplete workloads must invalidate previous reports'
}
$loadRows[1].Complete='True'
"Clean,True,True,Complete,$segment,2039" | Add-Content -LiteralPath "$folder\test34-capture.csv"
Invoke-MatchFixture
if (Test-Path -LiteralPath $report) { throw 'Ambiguous captures must not be compared' }
