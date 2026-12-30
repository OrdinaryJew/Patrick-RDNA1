# Compare like-sized native 1080p Clean workloads. A one-to-one pairing of
# 10-second windows does not establish identical scenery, traffic or weather.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$report=Join-Path $Output 'test34-workload.csv'
$detail=Join-Path $Output 'test34-workload-pairs.csv'
$comparison=Join-Path $Output 'test34-direct-comparison.csv'
$pairing=Join-Path $Output 'test34-direct-pairs.csv'
foreach ($old in $report,$detail,$comparison,$pairing) {
    if ([IO.File]::Exists($old)) { Remove-Item -LiteralPath $old -Force }
}
function Read-Workload24([string]$Path) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le 1MB) {
        Import-Csv -LiteralPath $Path
    }
}
if (![IO.File]::Exists("$Output\active-profile.txt")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '34' -or $meta.Trial -ne 'PatrickUnified' -or $meta.Scene -ne 'Driving' -or
    $meta.CaptureMode -ne 'Clean' -or $meta.ProfileGpu -ne 'False' -or $meta.CoarseGpu -ne 'False' -or
    $meta.ManualSeconds -ne '180' -or $meta.FrameGeneration -ne 'Off' -or $meta.Rgp -ne 'False' -or
    $meta.LocalReuseRequested -ne 'True' -or $meta.ComputeBaseline -ne 'Test32' -or $meta.OptimizedComputeRequested -ne 'False' -or $meta.DirectVertexRequested -notin 'True','False' -or $meta.IndirectTrialRequested -ne $meta.DirectVertexRequested -or $meta.PipelineReplay -ne 'Full' -or $meta.LayoutsEnabled -ne 'True' -or $meta.TopologyRequested -ne 'False') {
    return
}
$size=@(Read-Workload24 "$Output\resolution.csv")
if ($size.Count -ne 1 -or $size[0].Matched -ne 'True' -or $size[0].FirstQueryPin -ne 'True' -or
    $size[0].Internal -ne '1920x1080' -or $size[0].Output -ne '1920x1080' -or $size[0].FirstInternal -ne '1920x1080') { return }
$receipt=@(Read-Workload24 "$Output\test34-capture.csv")
if ($receipt.Count -ne 1) { return }
$drive=$receipt[0]
if ($drive.Mode -ne 'Clean' -or $drive.ManualComplete -ne 'True' -or $drive.BenchmarkEligible -ne 'True' -or
    $drive.Status -ne 'Complete' -or $drive.Segment -notmatch '^Manual\d+-\d+$' -or $drive.Rows -notmatch '^[1-9]\d{0,7}$') { return }
$segment=Join-Path $Output $drive.Segment
$previous=@(Read-Workload24 "$PSScriptRoot\clean-reference.csv")
$windows=@(Read-Workload24 "$segment\workload-windows.csv")
$timing=@(Read-Workload24 "$segment\frame-windows.csv")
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

# Store exactly 18 derived windows per arm. Never retain logs, scene data,
# file paths, addresses or user identifiers in the rolling comparison.
# Direct draws bypass the mesh batch. Add them back for a demand estimate.
# Never select pairs on the number of batches the treatment is trying to reduce.
$nativeRows=@(Read-Workload24 "$segment\bottleneck-windows.csv")
if ($nativeRows.Count -ne 18) { return }
$directAt=@{}
$conditionalAt=@{}
foreach ($sample in $nativeRows) {
    $k=$sample.StartSecond
    if ($k -notmatch $grid -or $directAt.ContainsKey($k) -or $sample.Complete -ne 'True' -or
        $sample.render27_draws_delta -notmatch '^\d{1,9}$' -or
        $sample.indirect32_recorded_delta -notmatch '^\d{1,9}$' -or
        $sample.indirect32_conflict_delta -ne '0') { return }
    if ($meta.DirectVertexRequested -eq 'False' -and
        ([long]$sample.render27_draws_delta -or [long]$sample.indirect32_recorded_delta)) { return }
    $conditionalAt[$k]=[long]$sample.indirect32_recorded_delta
    $directAt[$k]=[long]$sample.render27_draws_delta
}
# An enabled run must demonstrate both paths were exercised. The
# command count alone does not establish a GPU substitution.
if ($meta.DirectVertexRequested -eq 'True' -and
    ((($directAt.Values | Measure-Object -Sum).Sum -le 0) -or
     (($conditionalAt.Values | Measure-Object -Sum).Sum -le 0))) { return }
$arm=if ($meta.DirectVertexRequested -eq 'True') { 'Clean' } else { 'DirectOff' }
$latest=@(foreach ($w in $windows) {
    $r=$at[$w.Window]
    [pscustomobject][ordered]@{
        Native=$meta.Native; RuntimeHash=$meta.RuntimeHash; CacheGeneration=$meta.CacheGeneration
        GeometryHash=$meta.GeometryHash; PCIndexHash=$meta.PCIndexHash; PCIndexRows=$meta.PCIndexRows
        DirectCommands=$directAt[$w.Window]; ConditionalTrials=$conditionalAt[$w.Window]
        Demand=[math]::Round(([double]$w.mesh_items_per_frame + $directAt[$w.Window]/[double]$w.Presents),4)
        Arm=$arm; Segment=$drive.Segment; Rows=$drive.Rows; Window=$w.Window
        mesh_items_per_frame=$w.mesh_items_per_frame; mesh_batches_per_frame=$w.mesh_batches_per_frame
        mesh_indexed_draws_per_frame=$w.mesh_indexed_draws_per_frame
        MeanFrameMs=$r.MeanFrameMs; Frames=$r.Frames; AtLeast100ms=$r.AtLeast100ms
    }
})

# In both comparisons, normalize by the fixed control (T25 or Direct Off),
# regardless of run order. Never use timing or frame counts to select pairs.
function Write-Matched24($Control,$Treatment,[switch]$WithinBuild) {
    $a=if ($WithinBuild) { 'DirectOff' } else { 'T25' }
    $b=if ($WithinBuild) { 'Clean' } else { 'T34' }
    $summary=if ($WithinBuild) { $comparison } else { $report }
    $path=if ($WithinBuild) { $pairing } else { $detail }
    $candidates=foreach ($w in $Treatment) {
        foreach ($ref in $Control) {
            if ($WithinBuild) {
                if ($w.Window -ne $ref.Window) { continue }
                $demandChange=([double]$w.Demand-[double]$ref.Demand)/[double]$ref.Demand
                if ([Math]::Abs($demandChange) -gt 0.1) { continue }
            }
            $distance=0.0; $valid=$true
            $difference=foreach ($i in 0..2) {
                $key=$metrics[$i]
                $relative=([double]$w.$key-[double]$ref.$key)/[double]$ref.$key
                if (!$WithinBuild -and [math]::Abs($relative) -gt ($limits[$i]+1e-12)) { $valid=$false; break }
                $scaled=$relative/$limits[$i]
                $distance+=$scaled*$scaled
                [math]::Round(100.0*$relative,4)
            }
            if (!$valid) { continue }
            [pscustomobject][ordered]@{
                Segment=$drive.Segment; "${b}Second"=[int]$w.Window; "${a}Second"=[int]$ref.Window
                DemandDeltaPct=$(if ($WithinBuild) { [Math]::Round(100*$demandChange,4) })
                Distance=$distance; ItemsDeltaPct=$difference[0]; BatchesDeltaPct=$difference[1]
                IndexedDeltaPct=$difference[2]
                "${a}MeanMs"=[double]$ref.MeanFrameMs; "${b}MeanMs"=[double]$w.MeanFrameMs
                "${a}Frames"=[int]$ref.Frames; "${b}Frames"=[int]$w.Frames
                "${a}AtLeast100ms"=[int]$ref.AtLeast100ms; "${b}AtLeast100ms"=[int]$w.AtLeast100ms
            }
        }
    }
    $takenA=@{}; $takenB=@{}
    $pairs=@(foreach ($pair in ($candidates | Sort-Object Distance,"${b}Second","${a}Second")) {
        $secA=$pair."${a}Second"; $secB=$pair."${b}Second"
        if ($takenA[$secA] -or $takenB[$secB]) { continue }
        $takenA[$secA]=$true; $takenB[$secB]=$true
        $pair
    })
    $aggregate=[ordered]@{
        Segment=$drive.Segment; Status='Descriptive only. Traffic and scene uncontrolled.'
        MatchedWindows=$pairs.Count; TotalWindows=18; CoveragePct=[math]::Round(100.0*$pairs.Count/18,2)
        "${a}Frames"=0; "${b}Frames"=0; "${a}MeanMs"=$null; "${b}MeanMs"=$null; DeltaMs=$null
        "${a}AtLeast100msPct"=$null; "${b}AtLeast100msPct"=$null
    }
    if ($WithinBuild) {
        $aggregate.CleanSegment=$Treatment[0].Segment; $aggregate.DirectOffSegment=$Control[0].Segment
        $aggregate.EstimatedSavedMs=$null; $aggregate.FasterCleanWindows=$null
        $aggregate.Scope='Direct Off minus Clean, same archive and binary. Same route time and up to 10% difference in estimated mesh demand. Traffic uncontrolled.'
        $aggregate.ComparableArchive=$true
        $aggregate.DirectOffVerified=$true
        $aggregate.DirectOnCommands=($Treatment | Measure-Object DirectCommands -Sum).Sum
        $aggregate.ConditionalTrials=($Treatment | Measure-Object ConditionalTrials -Sum).Sum
        $aggregate.ComputeBaseline='Test32'
        $aggregate.MedianAbsDifferenceMs=$null
        $aggregate.MedianPairedSavedMs=$null
        $aggregate.MinPairedSavedMs=$null
        $aggregate.MaxPairedSavedMs=$null
        $aggregate.CleanFPS=$null
        $aggregate.DirectOffFPS=$null
    } else {
        $aggregate.Scope='Test 25 Clean. Native 1080p verified from the log with the pinned Test 24 label correction. Traffic uncontrolled.'
    }
    if ($pairs.Count) {
        foreach ($side in $a,$b) {
            $frames=0; $sum=0.0; $slow=0
            foreach ($pair in $pairs) {
                $frames+=$pair."${side}Frames"
                $sum+=$pair."${side}MeanMs"*$pair."${side}Frames"
                $slow+=$pair."${side}AtLeast100ms"
            }
            $aggregate["${side}Frames"]=$frames
            $aggregate["${side}MeanMs"]=[math]::Round($sum/$frames,4)
            $aggregate["${side}AtLeast100msPct"]=[math]::Round(100.0*$slow/$frames,4)
            if ($side -eq $a) { $meanA=$sum/$frames } else { $meanB=$sum/$frames }
        }
        $aggregate.DeltaMs=[math]::Round($meanB-$meanA,4)
        if ($WithinBuild) {
            $values=@($pairs | ForEach-Object { [double]$_.DirectOffMeanMs-[double]$_.CleanMeanMs } | Sort-Object)
            $mid=[int][math]::Floor($values.Count/2)
            $aggregate.MedianPairedSavedMs=[math]::Round(($values[$mid]+$values[$values.Count-1-$mid])/2.0,4)
            $absolute=@($values | ForEach-Object { [math]::Abs([double]$_) } | Sort-Object)
            $aggregate.MedianAbsDifferenceMs=[math]::Round(($absolute[$mid]+$absolute[$absolute.Count-1-$mid])/2.0,4)
            $aggregate.MinPairedSavedMs=[math]::Round($values[0],4)
            $aggregate.MaxPairedSavedMs=[math]::Round($values[-1],4)
            $aggregate.CleanFPS=[math]::Round(1000.0/$meanB,3)
            $aggregate.DirectOffFPS=[math]::Round(1000.0/$meanA,3)
            $aggregate.EstimatedSavedMs=[math]::Round($meanA-$meanB,4)
            $aggregate.FasterCleanWindows=@($pairs | Where-Object { $_.CleanMeanMs -lt $_.DirectOffMeanMs }).Count
        }
        $pairs | Sort-Object "${b}Second" | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
    } else { $aggregate.Status='No workloads within tolerance' }
    if ($WithinBuild) {
        Write-Host "Patrick Render    Matched $($pairs.Count) of 18 driving windows"
        if ($pairs.Count) {
            Write-Host "  Direct on    $($aggregate.CleanMeanMs) ms    Off    $($aggregate.DirectOffMeanMs) ms"
            Write-Host "  Estimated savings    $($aggregate.EstimatedSavedMs) ms per frame    Positive means faster with direct routes enabled"
            if ($pairs.Count -lt 9) { Write-Warning 'Few comparable windows. Repeat the same route.' }
        } else { Write-Warning 'No matching workloads. Repeat the same route for both Clean drives.' }
    }
    [pscustomobject]$aggregate | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
}

if ($arm -eq 'Clean') { Write-Matched24 -Control $previous -Treatment $latest }
if ($meta.Native -notmatch '^[a-f0-9]{40}$' -or $meta.RuntimeHash -notmatch '^[a-f0-9]{64}$' -or
    $meta.GeometryHash -cnotmatch '^[A-F0-9]{64}$' -or $meta.PCIndexHash -cnotmatch '^[A-F0-9]{64}$' -or
    $meta.PCIndexRows -notmatch '^\d{1,5}$' -or [int]$meta.PCIndexRows -gt 65536 -or
    $meta.CacheGeneration -cnotmatch '^local-[a-f0-9]{12}$' -or !$env:LOCALAPPDATA) { return }
$root=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test34'
if (![IO.Directory]::Exists($root)) { return }
. "$PSScriptRoot\..\test1\Storage.ps1"
$history=Join-Path $root 'workload34.csv'
Assert-PlainPath $history
$other=if ($arm -eq 'Clean') { 'DirectOff' } else { 'Clean' }

function Read-Control24 {
    if (![IO.File]::Exists($history) -or [IO.FileInfo]::new($history).Length -gt 64KB) { return }
    $all=@(Import-Csv -LiteralPath $history)
    if ($all.Count -notin 18,36) { return }
    $old=@($all | Where-Object Arm -CEQ $other)
    if ($old.Count -ne 18) { return }
    $seen=@{}; $count=0
    foreach ($r in $old) {
        if ($r.DirectCommands -notmatch '^\d{1,9}$' -or $r.ConditionalTrials -notmatch '^\d{1,9}$' -or
            ($other -eq 'DirectOff' -and ([long]$r.DirectCommands -or [long]$r.ConditionalTrials))) { return }
        if ($r.Native -cne $meta.Native -or $r.RuntimeHash -cne $meta.RuntimeHash -or
            $r.GeometryHash -cne $meta.GeometryHash -or $r.PCIndexHash -cne $meta.PCIndexHash -or $r.PCIndexRows -cne $meta.PCIndexRows -or
            $r.CacheGeneration -cne $meta.CacheGeneration -or $r.Segment -cnotmatch '^Manual\d+-\d+$' -or
            $r.Segment -cne $old[0].Segment -or $r.Segment -ceq $drive.Segment -or
            $r.Rows -notmatch '^[1-9]\d{0,7}$' -or $r.Rows -ne $old[0].Rows -or
            $r.Window -notmatch $grid -or $seen.ContainsKey($r.Window) -or
            $r.Frames -notmatch '^[1-9]\d{0,6}$' -or $r.AtLeast100ms -notmatch '^\d{1,7}$' -or
            [int]$r.AtLeast100ms -gt [int]$r.Frames) { return }
        foreach ($key in $metrics+'MeanFrameMs'+'Demand') {
            if ($r.$key -notmatch $number -or [double]$r.$key -le 0) { return }
        }
        $seen[$r.Window]=$true
        $count+=[int]$r.Frames
    }
    if ($other -eq 'Clean' -and
        ((($old | Measure-Object DirectCommands -Sum).Sum -le 0) -or
         (($old | Measure-Object ConditionalTrials -Sum).Sum -le 0))) { return }
    if ($count -eq [int]$old[0].Rows) { $old }
}
$otherRows=@(Read-Control24)
if ($otherRows.Count -eq 18) {
    if ($arm -eq 'Clean') { Write-Matched24 -Control $otherRows -Treatment $latest -WithinBuild }
    else { Write-Matched24 -Control $latest -Treatment $otherRows -WithinBuild }
}
# Replace atomically rather than writing through a hard link. Re-export only
# columns from the known current schema, including when retaining a control.
$temp=$history+'.'+[guid]::NewGuid().ToString('N')
$backup=$temp+'.old'
try {
    ($latest+$otherRows) | Export-Csv -LiteralPath $temp -NoTypeInformation -Encoding UTF8
    if ([IO.File]::Exists($history)) { [IO.File]::Replace($temp,$history,$backup) }
    else { [IO.File]::Move($temp,$history) }
} finally {
    [IO.File]::Delete($temp)
    [IO.File]::Delete($backup)
}
