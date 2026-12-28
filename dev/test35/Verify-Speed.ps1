[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test35 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'speed comparison'
$segment='Manual01-123'
$location=Join-Path $folder $segment
[void][IO.Directory]::CreateDirectory($location)
$report=Join-Path $folder 'test35-speed.csv'
$detail=Join-Path $folder 'test35-speed-windows.csv'
$blocks=Join-Path $folder 'test35-speed-blocks.csv'
$scriptPath=Join-Path $PSScriptRoot 'Speed.ps1'
function Set-SpeedFixture35([string]$Mode) {
    $diag=$Mode -eq 'Rotate'
    $kind=if ($diag) { 'Diagnostic' } else { 'Clean' }
    @('Generation=35','Trial=PatrickUnified','ManualSeconds=180','FrameGeneration=Off',
        "CaptureMode=$kind","ProfileGpu=$diag","SpeedMode=$Mode") | Set-Content "$folder\active-profile.txt"
    @('Matched,FirstQueryPin,Internal,Output,FirstInternal','True,True,1920x1080,1920x1080,1920x1080') |
        Set-Content "$folder\resolution.csv"
    @('Segment,Mode,Status,ManualComplete,BenchmarkEligible,Rows',"$segment,$kind,Complete,True,True,1900") |
        Set-Content "$folder\test35-capture.csv"
}
$permutations='012','120','201','021','210','102'
$computeMs=80,90,95,100,110,120
$combinedMs=70,80,75,90,95,85
$nativeFile=Join-Path $location 'bottleneck-windows.csv'
$timeFile=Join-Path $location 'frame-windows.csv'
$frames=@()
$counts=@()
foreach ($i in 0..17) {
    $block=[int][math]::Floor($i/3)
    $index=[int]$permutations[$block].Substring(($i%3),1)
    $ms=@(100,$computeMs[$block],$combinedMs[$block])[$index]
    $n=if ($i -eq 1) { 200 } else { 100 }
    $frames+=[pscustomobject]@{StartSecond=$i*10; Complete=$true; Frames=$n; MeanFrameMs=$ms}
    $bins=0,0,0
    $bins[$index]=$n
    if ($i -eq 0) { $bins[0]=80 }
    $held=if ($index) { 11 } else { 0 }
    $shadows=if ($index -eq 2) { 17 } else { 0 }
    $counts+=[pscustomobject]@{StartSecond=$i*10; Complete=$true; NativeSamples=$n
        speed35_reference_delta=$bins[0]; speed35_compute_delta=$bins[1]; speed35_combined_delta=$bins[2]
        speed35_low_held_delta=$held; speed35_half_held_delta=$held; speed35_full_held_delta=$held
        speed35_shadows_delta=$shadows; speed35_low_runs_delta=5; speed35_half_runs_delta=9; speed35_full_runs_delta=1}
}
$frames | Sort-Object StartSecond -Descending | Export-Csv $timeFile -NoTypeInformation
function Run-SpeedFixture35 {
    $counts | Export-Csv $nativeFile -NoTypeInformation
    & $scriptPath -Output $folder
}
Set-SpeedFixture35 Rotate
Run-SpeedFixture35
$out=@(Import-Csv $report)
$a=$out[1]
$b=$out[2]
if ($out.Count -ne 3 -or $a.Phase -ne 'Compute' -or [double]$a.MeanMs -ne 96.4286 -or [double]$a.FPS -ne 10.37 -or
    $a.ComparisonBlocks -ne 6 -or [double]$a.MedianSavedMs -ne 2.5 -or $a.Wins -ne 3 -or $a.ComputeHeld -ne 198 -or
    $a.ComputeRuns -ne 90 -or $b.Phase -ne 'Combined' -or $b.Shadows -ne 102 -or [double]$b.MedianSavedMs -ne 17.5 -or
    $b.Wins -ne 6 -or @(Import-Csv $blocks).Count -ne 6 -or @(Import-Csv $detail).Count -ne 18) {
    throw 'Wrong phase assignment, weight, intervention counts or paired savings.'
}
# A second manual segment in the same run gets an independent report.
$other='Manual02-456'
Copy-Item -LiteralPath $location -Destination "$folder\$other" -Recurse
"$other,Diagnostic,Complete,True,True,1900" | Add-Content "$folder\test35-capture.csv"
Run-SpeedFixture35
if (@(Import-Csv $report).Count -ne 6 -or @(Import-Csv $blocks | Where-Object Segment -eq $other).Count -ne 6) {
    throw 'Manual segments were mixed or ignored.'
}
Set-SpeedFixture35 Rotate
# Exactly 75 percent cannot establish a phase. A duplicated phase in another
# block must not borrow a reference window from the first block.
$counts[0].speed35_reference_delta=75
$counts[0].speed35_compute_delta=25
$counts[3].speed35_compute_delta=0
$counts[3].speed35_combined_delta=100
Run-SpeedFixture35
if (@(Import-Csv $report)[1].ComparisonBlocks -ne 4 -or
    @(Import-Csv $blocks | Where-Object Matched -eq 'False').Count -ne 2) { throw 'Compared a mixed or incomplete block.' }
$counts[0].speed35_reference_delta=100
$counts[0].speed35_compute_delta=0
$counts[3].speed35_compute_delta=100
$counts[3].speed35_combined_delta=0
foreach ($r in $counts) { $r.speed35_shadows_delta=0 }
Run-SpeedFixture35
$out=@(Import-Csv $report)
if ($out[2].MedianSavedMs -or $out[2].Wins -or $out[1].ComparisonBlocks -ne 6) {
    throw 'Missing shadows hid the compute comparison or authorized a combined claim.'
}
foreach ($r in $counts) {
    $r.speed35_low_held_delta=0
    $r.speed35_half_held_delta=0
    $r.speed35_full_held_delta=0
}
Run-SpeedFixture35
$out=@(Import-Csv $report)
if ($out[1].MedianSavedMs -or $out[1].Wins -or $out[1].ComparisonBlocks -ne '0' -or $out[1].Frames -ne 700) {
    throw 'No held calls should retain raw timing only.'
}
Set-SpeedFixture35 Reference
Run-SpeedFixture35
if ((Test-Path $report) -or (Test-Path $detail) -or (Test-Path $blocks)) { throw 'Clean rotation accepted or stale files survived.' }
foreach ($r in $counts) {
    $r.speed35_reference_delta=$r.NativeSamples
    $r.speed35_compute_delta=0
    $r.speed35_combined_delta=0
}
Run-SpeedFixture35
$clean=Import-Csv $report
if ($clean.Phase -ne 'Reference' -or $clean.Windows -ne 18 -or $clean.MedianSavedMs -or (Test-Path $blocks)) {
    throw 'A single Clean reference acquired a paired result.'
}
$counts[4].speed35_shadows_delta=7
Run-SpeedFixture35
if (Test-Path $report) { throw 'Scored a reference with reductions.' }
Set-SpeedFixture35 Combined
foreach ($r in $counts) {
    $r.speed35_combined_delta=$r.NativeSamples
    $r.speed35_reference_delta=0
    $r.speed35_low_held_delta=1
}
$counts[0].speed35_reference_delta=15
$counts[0].speed35_combined_delta=85
Run-SpeedFixture35
$steady=Import-Csv $report
if ($steady.Phase -ne 'Combined' -or $steady.Reference -ne 15 -or $steady.Combined -ne 1885) {
    throw 'Combined Clean mode missing or pressure fallback miscounted.'
}
$counts[0].speed35_reference_delta=14
$counts[0].speed35_compute_delta=1
Run-SpeedFixture35
if (Test-Path $report) { throw 'Unexpected Compute phase in Combined Clean mode.' }
$counts[0].speed35_reference_delta=15
$counts[0].speed35_compute_delta=0
$counts[4].speed35_low_held_delta=-1
Run-SpeedFixture35
if (Test-Path $report) { throw 'Accepted a malformed intervention counter.' }
$counts[4].speed35_low_held_delta=1
$counts[4].StartSecond=0
Run-SpeedFixture35
if (Test-Path $report) { throw 'Accepted duplicate native window.' }
Write-Host 'Test 35 verified balanced rotations, frame weighting, missing reductions, fixed modes and malformed samples.'
