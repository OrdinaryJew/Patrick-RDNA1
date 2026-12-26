[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'match23'
$segment='Manual01-100'
$part=Join-Path $folder $segment
[void][IO.Directory]::CreateDirectory($part)
$runner="$PSScriptRoot\Workload.ps1"
$report="$folder\test23-workload.csv"
$detail="$folder\test23-workload-pairs.csv"
$ref=@(Import-Csv -LiteralPath "$PSScriptRoot\clean-reference.csv")
@('Generation=23','Trial=PatrickUnified','Scene=Driving','CaptureMode=Clean','ProfileGpu=False',
    'CoarseGpu=False','ManualSeconds=180','FrameGeneration=Off','Rgp=False','PipelineReplay=Full',
    'LayoutsEnabled=True','TopologyRequested=False') | Set-Content -LiteralPath "$folder\active-profile.txt"
@('Matched,FirstQueryPin,Internal,Output,FirstInternal','True,True,1920x1080,1920x1080,1920x1080') |
    Set-Content -LiteralPath "$folder\resolution.csv"
@('Mode,ManualComplete,BenchmarkEligible,Status,Segment,Rows',"Clean,True,True,Complete,$segment,2075") |
    Set-Content -LiteralPath "$folder\test23-capture.csv"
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
function Invoke-MatchFixture {
    $loadRows | Export-Csv -LiteralPath "$part\workload-windows.csv" -NoTypeInformation
    & $runner -Output $folder
}
Invoke-MatchFixture
$full=Import-Csv -LiteralPath $report
$pairs=@(Import-Csv -LiteralPath $detail)
if ($pairs.Count -ne 18 -or $full.MatchedWindows -ne 18 -or $full.CoveragePct -ne 100 -or
    $full.T23Frames -ne 2075 -or [math]::Abs([double]$full.T22MeanMs - 86.6975) -gt 0.0001 -or
    [double]$full.DeltaMs -ne 0 -or @($pairs | Where-Object { $_.T23Second -ne $_.T22Second }).Count) {
    throw 'Clean self-comparison must recover the frame-weighted baseline in any row order'
}
foreach ($row in $loadRows) { $row.mesh_indexed_draws_per_frame='1' }
Invoke-MatchFixture
$none=Import-Csv -LiteralPath $report
if ($none.MatchedWindows -ne 0 -or $none.T22MeanMs -or (Test-Path -LiteralPath $detail)) {
    throw 'Unmatched workloads must report zero coverage without stale timings'
}
foreach ($key in 'mesh_items_per_frame','mesh_batches_per_frame','mesh_indexed_draws_per_frame') {
    $loadRows[0].$key=$ref[1].$key
    $loadRows[1].$key=$ref[1].$key
}
Invoke-MatchFixture
$pairs=@(Import-Csv -LiteralPath $detail)
if ($pairs.Count -ne 1 -or $pairs[0].T22Second -ne 10 -or $pairs[0].T23Second -ne 0) {
    throw 'Duplicate workloads must compete for one baseline window with deterministic tie breaking'
}
$loadRows[1].Complete='False'
Invoke-MatchFixture
if ((Test-Path -LiteralPath $report) -or (Test-Path -LiteralPath $detail)) {
    throw 'Incomplete workloads must invalidate previous reports'
}
$loadRows[1].Complete='True'
"Clean,True,True,Complete,$segment,2075" | Add-Content -LiteralPath "$folder\test23-capture.csv"
Invoke-MatchFixture
if (Test-Path -LiteralPath $report) { throw 'Ambiguous captures must not be compared' }
