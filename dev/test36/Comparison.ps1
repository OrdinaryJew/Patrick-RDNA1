# Match elapsed route time and mesh demand only. Neither the achieved frame
# rate nor the number of optimized operations enters the matching rule.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$summary=Join-Path $Output 'test36-comparison.csv'
$detail=Join-Path $Output 'test36-pairs.csv'
foreach ($p in $summary,$detail) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
function Read-Comparison36([string]$Path) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le 1MB) {
        Import-Csv -LiteralPath $Path
    }
}
if (![IO.File]::Exists("$Output\active-profile.txt")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$arm=$meta.Rendering36
if (!$env:LOCALAPPDATA -or $meta.Generation -ne '36' -or $meta.Trial -ne 'PatrickUnified' -or
    $arm -cnotin 'Candidate','Control' -or $meta.Scene -ne 'Driving' -or $meta.CaptureMode -ne 'Clean' -or
    $meta.ManualSeconds -ne '180' -or $meta.ProfileGpu -ne 'False' -or $meta.CoarseGpu -ne 'False' -or
    $meta.Rgp -ne 'False' -or $meta.FrameGeneration -ne 'Off' -or $meta.PipelineReplay -ne 'Full' -or
    $meta.LayoutsEnabled -ne 'True' -or $meta.LocalReuseRequested -ne 'True' -or
    $meta.DirectVertexRequested -ne 'False' -or $meta.IndirectTrialRequested -ne 'False' -or
    $meta.FullRate -ne 'True' -or $meta.ShadowCuts -ne 'False' -or
    $meta.OptimizedComputeRequested -ne [string]($arm -eq 'Candidate')) { return }
# Launch writes the archive and PC index identities after verifying both.
if ($meta.Native -notmatch '^[a-f0-9]{40}$' -or $meta.RuntimeHash -notmatch '^[a-f0-9]{64}$' -or
    $meta.CacheGeneration -cnotmatch '^local-[a-f0-9]{12}$' -or $meta.CachePrefix -notmatch '^[a-f0-9]{12}$' -or
    $meta.GeometryHash -notmatch '^[a-f0-9]{64}$' -or $meta.PCIndexHash -notmatch '^[a-f0-9]{64}$' -or
    $meta.PCIndexRows -notmatch '^\d{1,5}$' -or [int]$meta.PCIndexRows -gt 65536) { return }
$size=@(Read-Comparison36 "$Output\resolution.csv")
if ($size.Count -ne 1 -or $size[0].Matched -ne 'True' -or $size[0].FirstQueryPin -ne 'True' -or
    $size[0].FirstInternal -ne '1920x1080' -or $size[0].Output -ne '1920x1080' -or
    $size[0].Internal -ne '1920x1080') { return }
$receipt=@(Read-Comparison36 "$Output\test36-capture.csv")
if ($receipt.Count -ne 1) { return }
$drive=$receipt[0]
$id='^Manual[0-9]{1,6}-[0-9]{1,20}$'
if ($drive.Mode -ne 'Clean' -or $drive.ManualEnded -ne 'True' -or $drive.ManualComplete -ne 'True' -or
    $drive.BenchmarkEligible -ne 'True' -or $drive.Status -ne 'Complete' -or $drive.Segment -cnotmatch $id -or
    $drive.Rows -notmatch '^[1-9]\d{0,7}$') { return }
$folder=Join-Path $Output $drive.Segment
$grid='^(0|[1-9]0|1[0-7]0)$'
$number='^\d{1,10}(\.\d{1,12})?$'
$load=@{}; $frames=@{}; $routes=@{}
foreach ($table in 'workload','frame','bottleneck') {
    $rows=@(Read-Comparison36 "$folder\$table-windows.csv")
    if ($rows.Count -ne 18) { return }
    foreach ($row in $rows) {
        $second=if ($table -eq 'workload') { $row.Window } else { $row.StartSecond }
        if ($row.Complete -ne 'True' -or $second -notmatch $grid) { return }
        if ($table -eq 'workload') {
            if ($load.ContainsKey($second) -or $row.Presents -notmatch '^[1-9]\d{0,6}$' -or
                $row.mesh_items_per_frame -notmatch $number -or [double]$row.mesh_items_per_frame -le 0) { return }
            $load[$second]=$row.mesh_items_per_frame
        } elseif ($table -eq 'frame') {
            if ($frames.ContainsKey($second) -or $row.Frames -notmatch '^[1-9]\d{0,6}$' -or
                $row.MeanFrameMs -notmatch $number -or [double]$row.MeanFrameMs -le 0) { return }
            $frames[$second]=$row
        } else {
            if ($routes.ContainsKey($second) -or $row.render27_draws_delta -ne '0' -or
                $row.indirect32_recorded_delta -ne '0' -or $row.indirect32_conflict_delta -ne '0') { return }
            $routes[$second]=$true
        }
    }
}
$latest=@(foreach ($key in $load.Keys) {
    [pscustomobject][ordered]@{
        Native=$meta.Native; RuntimeHash=$meta.RuntimeHash; CacheGeneration=$meta.CacheGeneration
        CachePrefix=$meta.CachePrefix; GeometryHash=$meta.GeometryHash; PCIndexHash=$meta.PCIndexHash
        PCIndexRows=$meta.PCIndexRows; Segment=$drive.Segment; Arm=$arm; Rows=$drive.Rows
        Window=$key; Demand=$load[$key]; MeanMs=$frames[$key].MeanFrameMs; Frames=$frames[$key].Frames
    }
})
if (($latest | Measure-Object Frames -Sum).Sum -ne [int]$drive.Rows) { return }

# Persist only a validated summary per arm under the existing Test36 root.
$home36=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test36'
if (![IO.Directory]::Exists($home36)) { return }
. "$PSScriptRoot\..\test1\Storage.ps1"
$history=Join-Path $home36 'comparison36.csv'
Assert-PlainPath $history
$other=if ($arm -eq 'Candidate') { 'Control' } else { 'Candidate' }
function Read-Opposite36 {
    $all=@(Read-Comparison36 $history)
    if ($all.Count -notin 18,36) { return }
    $prior=@($all | Where-Object Arm -CEQ $other)
    if ($prior.Count -ne 18) { return }
    $seen=@{}; $total=0
    foreach ($r in $prior) {
        foreach ($field in 'Native','RuntimeHash','CacheGeneration','CachePrefix','GeometryHash','PCIndexHash','PCIndexRows') {
            if ($r.$field -cne $meta.$field) { return }
        }
        if ($r.Segment -cnotmatch $id -or $r.Segment -cne $prior[0].Segment -or $r.Segment -eq $drive.Segment -or
            $r.Rows -notmatch '^[1-9]\d{0,7}$' -or $r.Rows -ne $prior[0].Rows -or
            $r.Window -notmatch $grid -or $seen.ContainsKey($r.Window) -or $r.Frames -notmatch '^[1-9]\d{0,6}$' -or
            $r.Demand -notmatch $number -or [double]$r.Demand -le 0 -or
            $r.MeanMs -notmatch $number -or [double]$r.MeanMs -le 0) { return }
        $seen[$r.Window]=$true
        $total+=[int]$r.Frames
    }
    if ($total -eq [int]$prior[0].Rows) { $prior }
}
$priorRows=@(Read-Opposite36)
$temp=$history+'.'+[guid]::NewGuid().ToString('N')
$backup=$temp+'.old'
try {
    ($latest+$priorRows) | Export-Csv -LiteralPath $temp -NoTypeInformation -Encoding UTF8
    if ([IO.File]::Exists($history)) { [IO.File]::Replace($temp,$history,$backup) }
    else { [IO.File]::Move($temp,$history) }
} finally {
    [IO.File]::Delete($temp)
    [IO.File]::Delete($backup)
}
if ($priorRows.Count -ne 18) {
    Write-Host "Test 36    Saved $arm. Run the matching $other drive on the same route."
    return
}
$control=@{}; $candidate=@{}
foreach ($r in ($latest+$priorRows)) {
    if ($r.Arm -eq 'Control') { $control[$r.Window]=$r } else { $candidate[$r.Window]=$r }
}
$pairs=@(foreach ($i in 0..17) {
    $k=[string]($i*10)
    $a=$control[$k]; $b=$candidate[$k]
    $diff=([double]$b.Demand-[double]$a.Demand)/[double]$a.Demand
    if ([math]::Abs($diff) -gt (0.10+1e-12)) { continue }
    [pscustomobject][ordered]@{
        StartSecond=$k; ControlDemand=$a.Demand; CandidateDemand=$b.Demand
        DemandDeltaPct=[math]::Round(100*$diff,4)
        ControlMeanMs=$a.MeanMs; CandidateMeanMs=$b.MeanMs
        SavedMs=[math]::Round(([double]$a.MeanMs-[double]$b.MeanMs),6)
    }
})
# The 180-second drive includes unmatched traffic. Weight by recorded intervals
# so a slow window with fewer frames cannot inflate the full-drive comparison.
function Get-FullMean36([hashtable]$Windows) {
    $elapsed=0.0; $count=0L
    foreach ($item in $Windows.Values) {
        $elapsed+=[double]$item.MeanMs*[long]$item.Frames
        $count+=[long]$item.Frames
    }
    return ($elapsed/$count)
}
$fullA=Get-FullMean36 $control
$fullB=Get-FullMean36 $candidate
$result=[ordered]@{
    ControlFullMs=[math]::Round($fullA,4); CandidateFullMs=[math]::Round($fullB,4)
    FullDriveDeltaMs=[math]::Round(($fullA-$fullB),4); Target10Ms='Insufficient matches'
    CandidateSegment=$candidate['0'].Segment; ControlSegment=$control['0'].Segment
    MatchedWindows=$pairs.Count; TotalWindows=18; CoveragePct=[math]::Round(100.0*$pairs.Count/18,2)
    MeanSavedMs=$null; MedianSavedMs=$null; FasterCandidateWindows=$null
    Scope='Control minus Candidate. Full drive includes all frames. Equal weight per matched 10-second window within 10% of control mesh items per frame. Traffic and scenery uncontrolled.'
}
if ($pairs.Count) {
    $values=@($pairs | ForEach-Object { [double]$_.SavedMs } | Sort-Object)
    $mid=[int][math]::Floor($values.Count/2)
    $matchedMean=($values | Measure-Object -Average).Average
    $result.MeanSavedMs=[math]::Round($matchedMean,4)
    if ($pairs.Count -ge 9) {
        $result.Target10Ms=if (($fullA-$fullB) -ge 10 -and $matchedMean -ge 10) {
            'Reached on both means. Repeat and check visuals.'
        } elseif (($fullA-$fullB) -ge 10 -or $matchedMean -ge 10) {
            'Only one mean reached 10 ms. Repeat.'
        } else { 'Below 10 ms' }
    }
    $result.MedianSavedMs=[math]::Round(($values[$mid]+$values[$values.Count-1-$mid])/2.0,4)
    $result.FasterCandidateWindows=@($values | Where-Object { $_ -gt 0 }).Count
    $pairs | Export-Csv -LiteralPath $detail -NoTypeInformation -Encoding UTF8
    Write-Host "Test 36    $($pairs.Count)/18 windows    Control minus Candidate    Mean $($result.MeanSavedMs) ms    Median $($result.MedianSavedMs) ms"
}
Write-Host "Full drive    Control $($result.ControlFullMs) ms    Candidate $($result.CandidateFullMs) ms    Difference $($result.FullDriveDeltaMs) ms"
Write-Host "10 ms target    $($result.Target10Ms)"
if ($pairs.Count -lt 9) { Write-Warning 'Few comparable workloads. Repeat both drives along the same route.' }
[pscustomobject]$result | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
