# Use only small summaries. Do not scan native phases, pipeline archives or RGP.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { return }
$gen=[int]$meta.Generation
$folder="$PSScriptRoot\..\test$gen"
$prev=if ($gen -eq 62) { 60 } else { $gen-1 }
$mode=$meta.CaptureMode
$execution=Join-Path $Output "test$gen-execution.csv"
$comparison=Join-Path $Output "test$gen-program-comparison.csv"
foreach ($path in $execution,$comparison) {
    if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path -Force }
}
$manual=@(Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*' |
    Where-Object Name -Match '^Manual\d+-\d+$' | Sort-Object Name)
if (!$manual.Count) { return }

function Read-Table19([string]$path) {
    if (Test-Path -LiteralPath $path -PathType Leaf) { Import-Csv -LiteralPath $path }
}
function Get-Ratio19($numerator,$denominator,[double]$scale=100) {
    if ($denominator -gt 0) { [math]::Round($scale*$numerator/$denominator,4) }
}

# These are changes inside sampled windows. Startup events such as a one-time
# group_ready or candidates count can precede Manual01. Zero does not imply
# that the grouped path or learned pipeline set was disabled.
$fields='mesh19_grouped_batches','mesh19_index_records','mesh19_index_dispatches','mesh19_dispatches_saved',
    'mesh19_fallback_batches','mesh19_group_ready','pipeline19_candidates','pipeline19_ready',
    'pipeline19_cold','asset19_ram_hits','asset19_disk_reads','asset19_disk_us','asset19_no_layout'
$activity=foreach ($part in $manual) {
    $sum=@{}
    foreach ($key in $fields) { $sum[$key]=0L }
    $used=0; $seen=0; $presents=0L
    foreach ($w in (Read-Table19 "$($part.FullName)\bottleneck-windows.csv")) {
        $seen++
        if ($w.Complete -ne 'True' -or $w.native_present_ok_delta -notmatch '^[1-9]\d{0,9}$') { continue }
        $valid=$true
        foreach ($key in $fields) {
            if ($w.($key+'_delta') -notmatch '^\d{1,13}$') { $valid=$false; break }
        }
        if (!$valid) { continue }
        foreach ($key in $fields) { $sum[$key]+=[long]$w.($key+'_delta') }
        $presents+=[long]$w.native_present_ok_delta
        $used++
    }
    # Counters are sampled independently. A run boundary can split related
    # increments. Keep the raw counts but suppress inconsistent ratios.
    $balanced=$sum.mesh19_index_records -eq ($sum.mesh19_index_dispatches+$sum.mesh19_dispatches_saved)
    $batches=$sum.mesh19_grouped_batches+$sum.mesh19_fallback_batches
    $first=$sum.pipeline19_ready+$sum.pipeline19_cold
    $reads=$sum.asset19_ram_hits+$sum.asset19_disk_reads
    $row=[ordered]@{
        Segment=$part.Name; Mode=$mode; WindowsSeen=$seen; WindowsUsed=$used
        Status=if (!$used) { 'No qualifying windows' } elseif (!$balanced) { 'Check index totals' }
            elseif ($used -lt $seen) { 'Partial coverage' } else { 'Observed' }
        Presents=$(if ($used) { $presents })
        GroupedBatchPct=Get-Ratio19 $sum.mesh19_grouped_batches $batches
        GroupedIndexDispatchReductionPct=$(if ($balanced) { Get-Ratio19 $sum.mesh19_dispatches_saved $sum.mesh19_index_records })
        IndexDispatchesSavedPerPresent=$(if ($balanced) { Get-Ratio19 $sum.mesh19_dispatches_saved $presents 1 })
        LearnedReadyAtFirstRequestPct=Get-Ratio19 $sum.pipeline19_ready $first
        ObservedAssetRamHitPct=Get-Ratio19 $sum.asset19_ram_hits $reads
        ObservedDiskUsPerRead=Get-Ratio19 $sum.asset19_disk_us $sum.asset19_disk_reads 1
    }
    foreach ($key in $fields) { $row[$key]=if ($used) { $sum[$key] } }
    [pscustomobject]$row
}
$activity | Export-Csv -LiteralPath $execution -NoTypeInformation -Encoding UTF8

# The reference drives are separate manual runs at native 1080p. Total
# categories overlap their constituent programs. Do not add these rows.
if ($meta.ProfileGpu -ne 'True' -or $mode -notin 'Diagnostic','AMD Profile') { return }
$prior=@(Import-Csv -LiteralPath "$folder\reference.csv" | Where-Object Mode -eq $mode)
if ($gen -ge 21 -and $mode -ne 'Diagnostic') { return } # Test 20 AMD hung before the drive ended.
$eligibility=if ($gen -ge 21) { @(Read-Table19 "$Output\test$gen-capture.csv") }
$note=if ($gen -eq 62) { "Test 60 Diagnostic supplies historical native 1080p timings. Test 62 changes mesh and lighting. FSR runs cannot be compared with that native reference." }
    elseif ($gen -eq 61) { "Test 60 Diagnostic supplies historical GPU timings. Test 61 checks road and guardrail candidates. The optional Clean run uses the same renderer." } elseif ($gen -eq 60) { "Test 59 Diagnostic supplies historical GPU timings. Test 60 checks static geometry and potential road surfaces. The optional Clean run uses the same renderer." } elseif ($gen -eq 59) { "Test 58 Diagnostic supplies historical GPU timings. Test 59 checks indirect mesh pixels and compute reporting. The optional Clean run uses the same renderer." } elseif ($gen -eq 58) { "Test 57 Diagnostic supplies historical GPU timings. Test 58 compares row transforms with translation alone on indirect draws. The optional Clean run uses the same renderer." } elseif ($gen -eq 57) { "Test 56 Diagnostic supplies historical GPU timings. Test 57 checks coverage and input consistency on indirect draws. The optional Clean run uses the same renderer." } elseif ($gen -eq 56) { "Test 55 Diagnostic supplies historical GPU timings. Test 56 tests pose and perspective independently. The optional Clean run uses the same renderer." } elseif ($gen -eq 55) { "Test 54 Diagnostic supplies historical GPU timings. Test 55 compares surface reconstruction methods offscreen and identifies mesh targets. The optional Clean run uses the same renderer." } elseif ($gen -eq 54) { "Test 53 Diagnostic supplies historical GPU timings. Test 54 measures static geometry and surface layers. The optional Clean run uses the same renderer." } elseif ($gen -eq 53) { "Test 52 Diagnostic supplies historical GPU timings. Test 53 measures static reconstruction. The optional Clean run uses the same renderer." } elseif ($gen -eq 52) { "Test 51 Diagnostic supplies historical GPU timings. Test 52 measures static reconstruction. The optional Clean run uses the same renderer." } elseif ($gen -eq 51) { "Test 50 Diagnostic supplies the compute reference. Both Test 51 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 50) { "Test 49 Diagnostic supplies the compute reference. Both Test 50 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 49) { "Test 48 Diagnostic supplies the compute reference. Both Test 49 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 48) { "Test 47 Diagnostic supplies the compute reference. Both Test 48 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 47) { "Test 46 Diagnostic supplies the compute reference. Both Test 47 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 46) { "Test 45 Diagnostic supplies the compute reference. Both Test 46 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 45) { "Test 44 Diagnostic supplies the compute reference. Both Test 45 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 44) { "Test 43 Diagnostic supplies the compute reference. Both Test 44 profiles enable replay. The two drives cannot estimate savings from replay alone." } elseif ($gen -eq 43) { "Test 42's second diagnostic is a timing reference. Both Test 43 profiles enable replay. Their difference includes instrumentation overhead and cannot estimate savings." } elseif ($gen -eq 42) { "Test 41's second diagnostic drive is a timing reference only. It reported 1920x1080 but retained the Test 40 sizing label. Compare the two Test 42 clean drives on the same route to measure stored mesh replay with shared indexing." }
    elseif ($gen -eq 41) { "T40 second diagnostic is a timing reference. Use both Test 41 clean drives for the stored mesh comparison." }
    elseif ($gen -eq 40) { "T39 second diagnostic is a timing reference. Compare Test 40 clean drives with matched rendering for compute impact." }
    elseif ($gen -eq 39) { "T38 second diagnostic is a timing reference. Compare Test 39 clean drives with matched rendering for compute impact." }
    elseif ($gen -eq 38) { "T37 second diagnostic is a timing reference. Use the paired T38 clean drives for the combined replay and early path cost." }
    elseif ($gen -eq 37) { "T36 full-rate diagnostic. Use the matched Test 37 clean drives to measure the net effect of stored geometry." }
    elseif ($gen -eq 36) { "T35 mixed effects diagnostic. Timing reference only. Compare clean T36 controls for gains." }
    elseif ($gen -eq 35) { "T34 second diagnostic launch, first manual segment. Mixed phases in Test 35. See speed report." }
    elseif ($gen -eq 34) { "T33 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 33) { "T32 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 32) { "T31 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 31) { "T30 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 30) { "T29 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 29) { "T28 diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 28) { "T27 diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 27) { "T26 diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 26) { "T25 second diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 25) { "T24 final diagnostic drive, native 1080p. Traffic uncontrolled." }
    elseif ($gen -eq 24) { "T23 Diagnostic. 1080p reported, first query labelled T22. Traffic uncontrolled." }
    elseif ($gen -eq 23) { "T22 Diagnostic. Local templates and duplicate work sharing added. Traffic uncontrolled." }
    elseif ($gen -eq 22) { "T21 Diagnostic. Same profile. Traffic uncontrolled." }
    elseif ($gen -eq 21) { "T20 Diagnostic. Triangle reuse switched off. Traffic uncontrolled." }
    elseif ($gen -eq 20) { "T19 $mode. Route uncontrolled." }
    elseif ($mode -eq 'Diagnostic') { 'T18 high-traffic detour. Route uncontrolled.' }
    else { 'T18 AMD Profile. Trace timing changed. Route uncontrolled.' }
$number='^\d{1,12}(\.\d+)?([Ee][-+]?\d{1,2})?$'
$res=@(Read-Table19 "$Output\resolution.csv")
$native=$res.Count -eq 1 -and $res[0].Matched -eq 'True' -and $res[0].FirstQueryPin -eq 'True' -and
    $res[0].Internal -eq '1920x1080' -and $res[0].FirstInternal -eq '1920x1080' -and $res[0].Output -eq '1920x1080'
# Require both an explicit native request and native measurements. A fallback
# to 1080p during an FSR run must not score against the Test 60 reference.
if ($gen -eq 62 -and $meta.Navi62 -ne 'False') { $native=$false }
$same=$native -and $meta.Trial -eq 'PatrickUnified' -and $meta.Scene -eq 'Driving' -and
    $meta.CoarseGpu -eq 'False' -and $meta.FrameGeneration -eq 'Off' -and $meta.ManualSeconds -eq '180' -and
    $meta.LayoutsEnabled -eq 'True' -and $meta.TopologyRequested -eq [string]($gen -lt 21) -and
    $meta.Rgp -eq [string]($mode -eq 'AMD Profile')
$peaks=@(Read-Table19 "$Output\test$gen-peaks.csv")

# Repeated attempts can have different lowering paths. Only report exact static
# counts when the valid attempts agree. Every candidate remains in the raw CSV.
$stats='descriptor_queries','descriptor_reuse','dimension_queries','dimension_reuse',
    'math_queries','math_reuse','first_queries','first_reuse','integer_folds','packed_selects'
$compiled=@{}
foreach ($r in (Read-Table19 "$Output\test$gen-compute-compilations.csv")) {
    if ($r.shader -notmatch '^[0-9a-f]{16}$' -or $r.generation -ne '19' -or $r.dxil_bytes -notmatch '^[1-9]\d{0,11}$') { continue }
    $valid=$true
    foreach ($key in $stats) {
        if ($r.$key -notmatch '^\d{1,12}$') { $valid=$false; break }
    }
    if (!$valid) { continue }
    foreach ($kind in 'descriptor','dimension','math','first') {
        if ([long]$r.($kind+'_reuse') -gt [long]$r.($kind+'_queries')) { $valid=$false }
    }
    if (!$valid) { continue }
    $id=$r.shader
    if (!$compiled.ContainsKey($id)) { $compiled[$id]=@{ Records=0; First=$r; Varies=$false } }
    $item=$compiled[$id]
    $item.Records++
    foreach ($key in $stats) { if ($item.First.$key -ne $r.$key) { $item.Varies=$true } }
}
$results=foreach ($part in $manual) {
    if ($gen -ge 21) {
        $receipt=@($eligibility | Where-Object Segment -eq $part.Name)
        if ($receipt.Count -ne 1 -or $receipt[0].BenchmarkEligible -ne 'True') { continue }
    }
    $path=$part.FullName
    $gpu=@(Read-Table19 "$path\gpu-summary.csv")
    $summary=$gpu[0]
    $work=@(Read-Table19 "$path\workload-summary.csv")
    $peak=@($peaks | Where-Object Segment -eq $part.Name)
    $clock=if (Test-Path -LiteralPath "$path\capture-clock.txt" -PathType Leaf) {
        Get-Content -LiteralPath "$path\capture-clock.txt" -Raw | ConvertFrom-StringData
    }
    $issue=if (!$same) { 'Profile mismatch' }
        elseif ($clock.RequestedSeconds -ne '180' -or $peak.Count -ne 1 -or $peak[0].Complete -ne 'True' -or
            $peak[0].Gaps -ne '0' -or $peak[0].CaptureMode -ne $mode -or $peak[0].ProfileGpu -ne 'True') { 'Incomplete capture' }
        elseif ($gpu.Count -ne 1 -or $work.Count -ne 1 -or $work[0].Checks -ne 'OK' -or
            $summary.TimingStatus -ne 'OK' -or $summary.Frames -notmatch '^[1-9]\d*$' -or
            $summary.Windows -notmatch '^[1-9]\d*$' -or $summary.LostMarks -ne '0' -or
            $summary.CoveragePct -notmatch $number -or [double]$summary.CoveragePct -lt 90 -or
            [double]$summary.CoveragePct -gt 100 -or $summary.MainMs -notmatch $number -or
            [double]$summary.MainMs -le 0) { 'Timing review' }
    $now=@{}
    foreach ($r in (Read-Table19 "$path\compute-sensitivity.csv")) {
        if ($r.Program -notmatch '^[0-9a-f]{16}$') { continue }
        if ($now.ContainsKey($r.Program)) { $now[$r.Program]=$null } else { $now[$r.Program]=$r }
    }
    foreach ($base in $prior) {
        $id=$base.Program
        $total=$id -notmatch '^[0-9a-f]{16}$'
        $sample=$now[$id]
        $current=if ($total) { $summary.$id } else { $sample.MeanMs }
        $compile=$compiled[$id]
        $status=if ($issue) { $issue }
            elseif (!$total -and !$now.ContainsKey($id)) { 'No program timing' }
            elseif (!$total -and !$sample) { 'Duplicate program' }
            elseif ($current -notmatch $number) { 'Timing review' }
            elseif (!$total -and ($sample.TimingStatus -ne 'OK' -or $sample.Frames -ne $summary.Frames -or
                $sample.Windows -ne $summary.Windows -or $sample.ActiveWindows -notmatch '^[1-9]\d*$' -or
                [double]$sample.ActiveWindows -gt [double]$sample.Windows)) { 'Program timing review' }
            else { 'Descriptive only' }
        $row=[ordered]@{
            Segment=$part.Name; Mode=$mode; Program=$id; IsTotal=$total; Status=$status; Scope=$note
            "T$($prev)MeanMs"=$base.MeanMs; "T$($gen)MeanMs"=$current
            DeltaMs=$(if ($status -eq 'Descriptive only') { [math]::Round([double]$current-[double]$base.MeanMs,6) })
            "T$($prev)SpansPerFrame"=$base.SpansPerFrame; "T$($gen)SpansPerFrame"=$sample.SpansPerFrame
            "T$($prev)UsPerSpan"=$base.UsPerSpan; "T$($gen)UsPerSpan"=$sample.UsPerSpan
            "T$($prev)ActiveWindows"=$base.ActiveWindows; "T$($gen)ActiveWindows"=$sample.ActiveWindows
            "T$($prev)Frames"=$base.Frames; "T$($gen)Frames"=$summary.Frames; "T$($prev)Windows"=$base.Windows; "T$($gen)Windows"=$summary.Windows
            "T$($prev)CoveragePct"=$base.CoveragePct; "T$($gen)CoveragePct"=$summary.CoveragePct
            StaticEvidence=if ($total) { 'Not applicable' } elseif (!$compile) { 'Unavailable' }
                elseif ($compile.Varies) { 'Varied candidates' } else { 'Compiler counts' }
            CompileRecords=$(if ($compile) { $compile.Records })
        }
        foreach ($key in $stats) { $row[$key]=if ($compile -and !$compile.Varies) { $compile.First.$key } }
        [pscustomobject]$row
    }
}
if ($results) { $results | Export-Csv -LiteralPath $comparison -NoTypeInformation -Encoding UTF8 }
