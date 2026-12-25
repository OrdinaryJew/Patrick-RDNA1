# Test 17 a75ac62fc014 PatrickUnified Diagnostic Manual01-1377905620377,
# native 1080p with generated layouts and triangle reuse. Main queue GPU
# samples cover 1,913 frames across 33 windows (96.42%, zero lost marks).
# This is a diagnostic workload comparison. Use Clean PresentMon results
# for driving performance. Program rows overlap totals and cannot be added.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
# Older and partial captures can omit individual counter fields.
Set-StrictMode -Off
$meta = Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$mode = $meta.CaptureMode
if ($meta.Generation -ne '18') { return }
$report=Join-Path $Output 'test18-program-comparison.csv'
# Recovered captures must not inherit a score from earlier, richer inputs.
if (Test-Path -LiteralPath $report -PathType Leaf) { Remove-Item -LiteralPath $report -Force }
if ($meta.ProfileGpu -ne 'True' -or $mode -ne 'Diagnostic') { return }
$manual = @(Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')
if (!$manual.Count) { return }

# Test 18 reuses the twelve complete shader IDs from the Test 17 input patch.
# Program selection alone does not prove a particular rewrite was used.
$patch=Get-Content -LiteralPath "$PSScriptRoot\..\test17\runtime.patch" -Raw
$block=[regex]::Match($patch,'(?ms)^\+pub\(super\) fn patrick_compute17\(h: u64\).*?^\+\}')
$targets=@{}
foreach ($hit in [regex]::Matches($block.Value,'0x([0-9a-f]{4}(?:_[0-9a-f]{4}){3})')) {
    $targets[$hit.Groups[1].Value.Replace('_','')]=0
}
if ($targets.Count -ne 12) { throw 'Unexpected compute target list' }
# Warm disk hits may have no compilation rows. Preserve missing values.
# Different compile attempts can produce different counts. Per-field maxima
# are static opportunities across candidates, never executed work or savings.
$compiled=Join-Path $Output 'test18-compute-compilations.csv'
$stats='cbv_short','cbv_hits','dpp_plans','dpp_generic','lane_counts','byte_streams',
    'wave_reads','wave_reused','zero_pairs','full_fields','atomic_sites','shuffle_sites',
    'sample_sites','conditional_branches','special_math'
$observed=@{}
if (Test-Path -LiteralPath $compiled -PathType Leaf) {
    foreach ($record in (Import-Csv -LiteralPath $compiled)) {
        $id=$record.shader
        if (!$id -or !$targets.ContainsKey($id) -or $record.generation -ne '18' -or
            $record.dxil_bytes -notmatch '^[1-9]\d{0,11}$') { continue }
        $targets[$id]++
        if (!$observed.ContainsKey($id)) { $observed[$id]=@{} }
        $counts=$observed[$id]
        foreach ($field in $stats) {
            $value=$record.$field
            if ($value -match '^\d{1,12}$' -and
                (!$counts.ContainsKey($field) -or [long]$value -gt $counts[$field])) {
                $counts[$field]=[long]$value
            }
        }
    }
}

$totals = 'MainMs','ComputeMs','MeshMs','MeshCSMs','RasterMs','CompactMs','PrepareMs','DrawsMs','AmbientMs','GapsMs'
$prior = @{}
$order = [Collections.Generic.List[string]]::new()
foreach ($row in (Import-Csv -LiteralPath "$PSScriptRoot\reference.csv")) {
    if ($row.Mode -ne $mode) { continue }
    $prior.Add($row.Program,$row)
    $order.Add($row.Program)
}
if (!$prior.ContainsKey('MainMs')) { throw "Missing Test 17 $mode reference" }

$res = @(if (Test-Path -LiteralPath "$Output\resolution.csv") { Import-Csv -LiteralPath "$Output\resolution.csv" })
$native = $res.Count -eq 1 -and $res[0].Matched -eq 'True' -and $res[0].FirstQueryPin -eq 'True' -and
    $res[0].FirstInternal -eq '1920x1080' -and $res[0].Internal -eq '1920x1080' -and $res[0].Output -eq '1920x1080'
$trace = $meta.Rgp -eq 'False' -and $meta.TraceTriggerFrame -eq '0'
$matchesRun = $native -and $trace -and $meta.Trial -eq 'PatrickUnified' -and $meta.Scene -eq 'Driving' -and
    $meta.CoarseGpu -eq 'False' -and $meta.FrameGeneration -eq 'Off' -and $meta.LayoutsEnabled -eq 'True' -and
    $meta.TopologyRequested -eq 'True' -and $meta.ManualSeconds -eq '180'
$peakFile = "$Output\test18-peaks.csv"
if (!(Test-Path -LiteralPath $peakFile)) { $peakFile = "$Output\test17-peaks.csv" }
if (!(Test-Path -LiteralPath $peakFile)) { $peakFile = "$Output\test16-peaks.csv" }
$peaks = @(if (Test-Path -LiteralPath $peakFile) { Import-Csv -LiteralPath $peakFile })
$number = '^\d{1,12}(\.\d+)?([Ee][-+]?\d{1,2})?$'

# Build one index per manual segment. Read each small summary exactly once,
# without re-reading native.phases.csv or expanding an RGP file.
$rows = foreach ($dir in $manual) {
    $path = $dir.FullName
    $gpu = @(if (Test-Path -LiteralPath "$path\gpu-summary.csv") { Import-Csv -LiteralPath "$path\gpu-summary.csv" })
    if ($gpu.Count -ne 1) { continue }
    $summary = $gpu[0]
    $work = @(if (Test-Path -LiteralPath "$path\workload-summary.csv") { Import-Csv -LiteralPath "$path\workload-summary.csv" })
    $clock = if (Test-Path -LiteralPath "$path\capture-clock.txt") {
        Get-Content -LiteralPath "$path\capture-clock.txt" -Raw | ConvertFrom-StringData
    }
    $peak = @($peaks | Where-Object Segment -eq $dir.Name)
    $issue = if (!$matchesRun) { 'Profile mismatch' }
        elseif ($clock.RequestedSeconds -ne '180' -or $peak.Count -ne 1 -or $peak[0].Complete -ne 'True' -or
            $peak[0].CaptureMode -ne $mode -or $peak[0].ProfileGpu -ne 'True') { 'Incomplete manual capture' }
        elseif ($work.Count -ne 1 -or $work[0].Checks -ne 'OK' -or $summary.TimingStatus -ne 'OK' -or
            $summary.Frames -notmatch '^[1-9]\d*$' -or $summary.Windows -notmatch '^[1-9]\d*$' -or
            $summary.LostMarks -ne '0' -or $summary.CoveragePct -notmatch $number -or
            [double]$summary.CoveragePct -lt 90 -or
            $summary.MainMs -notmatch $number -or [double]$summary.MainMs -le 0) { 'T18 timing review' }

    $now = @{}
    $additional = [Collections.Generic.List[string]]::new()
    foreach ($key in $totals) {
        if ($null -eq $summary.$key) { continue }
        $now[$key] = [pscustomobject]@{ MeanMs=$summary.$key; TimingStatus=$summary.TimingStatus
            Frames=$summary.Frames; Windows=$summary.Windows }
    }
    foreach ($stage in 'compute','mesh') {
        $file = Join-Path $path "$stage-sensitivity.csv"
        if (!(Test-Path -LiteralPath $file)) { continue }
        foreach ($entry in (Import-Csv -LiteralPath $file)) {
            $key = $entry.Program
            if (!$key -or $key -in $totals) { continue }
            if ($now.ContainsKey($key)) { $now[$key]=$null; continue }
            $now[$key]=$entry
            if (!$prior.ContainsKey($key)) { $additional.Add($key) }
        }
    }
    foreach ($key in ($order.ToArray() + $additional.ToArray())) {
        $base = $prior[$key]
        $sample = $now[$key]
        $total = $key -in $totals
        $delta = $review = $null
        $state = if (!$now.ContainsKey($key)) { 'T17 only' }
            elseif ($null -eq $sample) { 'Duplicate program' }
            elseif ($null -eq $base) { 'T18 only' }
            elseif ($issue) { $issue }
            elseif ($sample.TimingStatus -ne 'OK' -or $sample.MeanMs -notmatch $number -or
                $sample.Frames -ne $summary.Frames -or $sample.Windows -ne $summary.Windows -or
                (!$total -and ($sample.ActiveWindows -notmatch '^[1-9]\d*$' -or
                    [double]$sample.ActiveWindows -gt [double]$sample.Windows))) { 'T18 timing review' }
            elseif ($base.TimingStatus -ne 'OK') {
                $review = [math]::Round([double]$sample.MeanMs - [double]$base.MeanMs,6)
                'T17 timing review'
            } else {
                $delta = [math]::Round([double]$sample.MeanMs - [double]$base.MeanMs,6)
                'Matched'
            }
        $result=[ordered]@{
            Segment=$dir.Name; Mode=$mode; Program=$key; IsTotal=$total; Status=$state
            ReferenceSegment='Manual01-1377905620377'; Scope='Diagnostic GPU timings only'
            T17CoveragePct=96.42; T18CoveragePct=$summary.CoveragePct
            Compute18Target=$targets.ContainsKey($key)
            ObservedCompilations=if ($targets.ContainsKey($key)) { $targets[$key] } else { $null }
            T17MeanMs=$base.MeanMs; T18MeanMs=$sample.MeanMs; DeltaMs=$delta; ReviewOnlyDeltaMs=$review
            T17SpansPerFrame=$base.SpansPerFrame; T18SpansPerFrame=$sample.SpansPerFrame
            T17UsPerSpan=$base.UsPerSpan; T18UsPerSpan=$sample.UsPerSpan
            T17ActiveWindows=$base.ActiveWindows; T18ActiveWindows=$sample.ActiveWindows
            T17Windows=$base.Windows; T18Windows=$sample.Windows
            T17Frames=$base.Frames; T18Frames=$sample.Frames
            T17Timing=$base.TimingStatus; T18Timing=$sample.TimingStatus
        }
        $counts=$observed[$key]
        foreach ($field in $stats) {
            $result["Max_$field"]=if ($counts) { $counts[$field] } else { $null }
        }
        [pscustomobject]$result
    }
}
if ($rows) {
    $rows | Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8
}
