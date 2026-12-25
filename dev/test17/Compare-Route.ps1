# Reference: PatrickUnified Test 16 bb0857654f53, native 1080p, layouts on.
# Diagnostic Manual01-1225923154966 had four mesh misses and requires review.
# AMD Profile Manual01-1244017467115 used trigger 4750. Both were 180 s.
# Main queue means come directly from gpu-summary and *-sensitivity. Totals
# overlap individual programs. Never add them or fold in asynchronous work.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
$meta = Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$mode = $meta.CaptureMode
if ($meta.Generation -ne '17' -or $meta.ProfileGpu -ne 'True' -or
    $mode -notin 'Diagnostic','AMD Profile') { return }
$manual = @(Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')
if (!$manual.Count) { return }

# Pull target identities from the exact native patch used by staging.
# Program selection alone does not prove a particular rewrite was used.
$patch=Get-Content -LiteralPath "$PSScriptRoot\runtime.patch" -Raw
$block=[regex]::Match($patch,'(?ms)^\+pub\(super\) fn patrick_compute17\(h: u64\).*?^\+\}')
$targets=@{}
foreach ($hit in [regex]::Matches($block.Value,'0x([0-9a-f]{4}(?:_[0-9a-f]{4}){3})')) {
    $targets[$hit.Groups[1].Value.Replace('_','')]=0
}
if ($targets.Count -ne 12) { throw 'Unexpected compute target list' }
$compiled=Join-Path $Output 'test17-compute-compilations.csv'
if (Test-Path -LiteralPath $compiled -PathType Leaf) {
    foreach ($record in (Import-Csv -LiteralPath $compiled)) {
        if ($targets.ContainsKey($record.shader)) { $targets[$record.shader]++ }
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
if (!$prior.ContainsKey('MainMs')) { throw "Missing Test 16 $mode reference" }

$res = @(if (Test-Path -LiteralPath "$Output\resolution.csv") { Import-Csv -LiteralPath "$Output\resolution.csv" })
$native = $res.Count -eq 1 -and $res[0].Matched -eq 'True' -and $res[0].FirstQueryPin -eq 'True' -and
    $res[0].FirstInternal -eq '1920x1080' -and $res[0].Internal -eq '1920x1080' -and $res[0].Output -eq '1920x1080'
$trace = if ($mode -eq 'AMD Profile') {
    $rgp=Join-Path $Output 'Patrick T17 - AMD Profile.rgp'
    $meta.Rgp -eq 'True' -and $meta.TraceTriggerFrame -eq '4750' -and
        (Test-Path -LiteralPath $rgp -PathType Leaf) -and (Get-Item -LiteralPath $rgp).Length -ge 32
} else {
    $meta.Rgp -eq 'False' -and $meta.TraceTriggerFrame -eq '0'
}
$matchesRun = $native -and $trace -and $meta.Trial -eq 'PatrickUnified' -and $meta.Scene -eq 'Driving' -and
    $meta.CoarseGpu -eq 'False' -and $meta.FrameGeneration -eq 'Off' -and $meta.LayoutsEnabled -eq 'True' -and
    $meta.TopologyRequested -eq 'True' -and $meta.ManualSeconds -eq '180'
$peakFile = "$Output\test17-peaks.csv"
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
            $summary.MainMs -notmatch $number -or [double]$summary.MainMs -le 0) { 'T17 timing review' }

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
        $state = if (!$now.ContainsKey($key)) { 'T16 only' }
            elseif ($null -eq $sample) { 'Duplicate program' }
            elseif ($null -eq $base) { 'T17 only' }
            elseif ($issue) { $issue }
            elseif ($sample.TimingStatus -ne 'OK' -or $sample.MeanMs -notmatch $number -or
                $sample.Frames -ne $summary.Frames -or $sample.Windows -ne $summary.Windows -or
                (!$total -and ($sample.ActiveWindows -notmatch '^[1-9]\d*$' -or
                    [double]$sample.ActiveWindows -gt [double]$sample.Windows))) { 'T17 timing review' }
            elseif ($base.TimingStatus -ne 'OK') {
                $review = [math]::Round([double]$sample.MeanMs - [double]$base.MeanMs,6)
                'T16 timing review'
            } else {
                $delta = [math]::Round([double]$sample.MeanMs - [double]$base.MeanMs,6)
                'Matched'
            }
        [pscustomobject]@{
            Segment=$dir.Name; Mode=$mode; Program=$key; IsTotal=$total; Status=$state
            Compute17Target=$targets.ContainsKey($key)
            ObservedCompilations=if ($targets.ContainsKey($key)) { $targets[$key] } else { $null }
            T16MeanMs=$base.MeanMs; T17MeanMs=$sample.MeanMs; DeltaMs=$delta; ReviewOnlyDeltaMs=$review
            T16SpansPerFrame=$base.SpansPerFrame; T17SpansPerFrame=$sample.SpansPerFrame
            T16UsPerSpan=$base.UsPerSpan; T17UsPerSpan=$sample.UsPerSpan
            T16ActiveWindows=$base.ActiveWindows; T17ActiveWindows=$sample.ActiveWindows
            T16Windows=$base.Windows; T17Windows=$sample.Windows
            T16Frames=$base.Frames; T17Frames=$sample.Frames
            T16Timing=$base.TimingStatus; T17Timing=$sample.TimingStatus
        }
    }
}
if ($rows) {
    $rows | Export-Csv -LiteralPath "$Output\test17-program-comparison.csv" -NoTypeInformation -Encoding UTF8
}
