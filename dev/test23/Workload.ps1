# Compare like-sized native 1080p Clean workloads. A one-to-one pairing of
# 10-second windows does not establish identical scenery, traffic or weather.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$report=Join-Path $Output 'test23-workload.csv'
$detail=Join-Path $Output 'test23-workload-pairs.csv'
foreach ($old in $report,$detail) {
    if ([IO.File]::Exists($old)) { Remove-Item -LiteralPath $old -Force }
}
function Read-Workload23([string]$Path) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le 1MB) {
        Import-Csv -LiteralPath $Path
    }
}
if (![IO.File]::Exists("$Output\active-profile.txt")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '23' -or $meta.Trial -ne 'PatrickUnified' -or $meta.Scene -ne 'Driving' -or
    $meta.CaptureMode -ne 'Clean' -or $meta.ProfileGpu -ne 'False' -or $meta.CoarseGpu -ne 'False' -or
    $meta.ManualSeconds -ne '180' -or $meta.FrameGeneration -ne 'Off' -or $meta.Rgp -ne 'False' -or
    $meta.PipelineReplay -ne 'Full' -or $meta.LayoutsEnabled -ne 'True' -or $meta.TopologyRequested -ne 'False') {
    return
}
$size=@(Read-Workload23 "$Output\resolution.csv")
if ($size.Count -ne 1 -or $size[0].Matched -ne 'True' -or $size[0].FirstQueryPin -ne 'True' -or
    $size[0].Internal -ne '1920x1080' -or $size[0].Output -ne '1920x1080' -or $size[0].FirstInternal -ne '1920x1080') { return }
$receipt=@(Read-Workload23 "$Output\test23-capture.csv")
if ($receipt.Count -ne 1) { return }
$drive=$receipt[0]
if ($drive.Mode -ne 'Clean' -or $drive.ManualComplete -ne 'True' -or $drive.BenchmarkEligible -ne 'True' -or
    $drive.Status -ne 'Complete' -or $drive.Segment -notmatch '^Manual\d+-\d+$' -or $drive.Rows -notmatch '^[1-9]\d{0,7}$') { return }
$segment=Join-Path $Output $drive.Segment
$previous=@(Read-Workload23 "$PSScriptRoot\clean-reference.csv")
$windows=@(Read-Workload23 "$segment\workload-windows.csv")
$timing=@(Read-Workload23 "$segment\frame-windows.csv")
if ($previous.Count -ne 18 -or $windows.Count -ne 18 -or $timing.Count -ne 18) { return }

# Use the same validated positions for all tables, independent of row order.
$grid='^(0|[1-9]0|1[0-7]0)$'
$metrics='mesh_items_per_frame','mesh_batches_per_frame','mesh_indexed_draws_per_frame'
$limits=0.05,0.05,0.075
$number='^\d{1,10}(\.\d{1,12})?$'
foreach ($table in 'previous','windows','timing') {
    $rows=Get-Variable -Name $table -ValueOnly
    $seen=@{}
    foreach ($row in $rows) {
        $start=if ($table -eq 'timing') { $row.StartSecond } else { $row.Window }
        if ($start -notmatch $grid -or $seen.ContainsKey($start)) { return }
        $seen[$start]=$true
        if ($table -ne 'previous' -and $row.Complete -ne 'True') { return }
        if ($table -ne 'timing') {
            foreach ($key in $metrics) {
                if ($row.$key -notmatch $number -or [double]$row.$key -le 0) { return }
            }
        }
        if ($table -ne 'windows') {
            if ($row.MeanFrameMs -notmatch $number -or [double]$row.MeanFrameMs -le 0 -or
                $row.Frames -notmatch '^[1-9]\d{0,6}$' -or $row.AtLeast100ms -notmatch '^\d{1,7}$' -or
                [int]$row.AtLeast100ms -gt [int]$row.Frames) { return }
        } elseif ($row.Presents -notmatch '^[1-9]\d{0,6}$') { return }
    }
}
$at=@{}
$totalFrames=0
foreach ($row in $timing) {
    $at[$row.StartSecond]=$row
    $totalFrames+=[int]$row.Frames
}
if ($totalFrames -ne [int]$drive.Rows) { return }

# Greedy nearest first, normalized by per-metric tolerances. Timing never
# participates in candidate selection, including tie breaks.
$candidates=foreach ($w in $windows) {
    foreach ($ref in $previous) {
        $distance=0.0
        $valid=$true
        $difference=foreach ($i in 0..2) {
            $key=$metrics[$i]
            $error22=([double]$w.$key-[double]$ref.$key)/[double]$ref.$key
            if ([math]::Abs($error22) -gt ($limits[$i]+1e-12)) { $valid=$false; break }
            $scaled=$error22/$limits[$i]
            $distance+=$scaled*$scaled
            [math]::Round(100.0*$error22,4)
        }
        if (!$valid) { continue }
        $current=$at[$w.Window]
        [pscustomobject][ordered]@{
            Segment=$drive.Segment; T23Second=[int]$w.Window; T22Second=[int]$ref.Window
            Distance=$distance; ItemsDeltaPct=$difference[0]; BatchesDeltaPct=$difference[1]
            IndexedDeltaPct=$difference[2]
            T22MeanMs=[double]$ref.MeanFrameMs; T23MeanMs=[double]$current.MeanFrameMs
            T22Frames=[int]$ref.Frames; T23Frames=[int]$current.Frames
            T22AtLeast100ms=[int]$ref.AtLeast100ms; T23AtLeast100ms=[int]$current.AtLeast100ms
        }
    }
}
$used21=@{}; $used22=@{}
$pairs=@(foreach ($pair in ($candidates | Sort-Object Distance,T23Second,T22Second)) {
    if ($used21[$pair.T22Second] -or $used22[$pair.T23Second]) { continue }
    $used21[$pair.T22Second]=$true; $used22[$pair.T23Second]=$true
    $pair
})
$aggregate=[ordered]@{
    Segment=$drive.Segment; Status='Descriptive only. Traffic and scene uncontrolled.'
    MatchedWindows=$pairs.Count; TotalWindows=18; CoveragePct=[math]::Round(100.0*$pairs.Count/18,2)
    T22Frames=0; T23Frames=0; T22MeanMs=$null; T23MeanMs=$null; DeltaMs=$null
    T22AtLeast100msPct=$null; T23AtLeast100msPct=$null
}
if ($pairs.Count) {
    $sum21=0.0; $sum22=0.0; $slow21=0; $slow22=0
    foreach ($pair in $pairs) {
        $aggregate.T22Frames+=$pair.T22Frames; $aggregate.T23Frames+=$pair.T23Frames
        $sum21+=$pair.T22MeanMs*$pair.T22Frames; $sum22+=$pair.T23MeanMs*$pair.T23Frames
        $slow21+=$pair.T22AtLeast100ms; $slow22+=$pair.T23AtLeast100ms
    }
    $mean21=$sum21/$aggregate.T22Frames; $mean22=$sum22/$aggregate.T23Frames
    $aggregate.T22MeanMs=[math]::Round($mean21,4)
    $aggregate.T23MeanMs=[math]::Round($mean22,4)
    $aggregate.DeltaMs=[math]::Round($mean22-$mean21,4)
    $aggregate.T22AtLeast100msPct=[math]::Round(100.0*$slow21/$aggregate.T22Frames,4)
    $aggregate.T23AtLeast100msPct=[math]::Round(100.0*$slow22/$aggregate.T23Frames,4)
    $pairs | Sort-Object T23Second | Export-Csv -LiteralPath $detail -NoTypeInformation -Encoding UTF8
} else { $aggregate.Status='No workloads within tolerance' }
[pscustomobject]$aggregate | Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8
