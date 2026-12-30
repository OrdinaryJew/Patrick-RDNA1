# Use one unit per column. A matching page, a submitted indirect command,
# and a direct mesh shader bypass have different meanings.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[switch]$WindowFunctionsOnly)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
# Require every expected row in capture order. A partial final row is
# evidence of where coverage stopped. Never skip an interior hole, reorder,
# infer a zero from a missing counter or count a partial row's deltas.
function Read-PatrickWindows28([string]$Folder,[string]$Id,[string[]]$Names) {
    if ($Id -cnotmatch '^Manual\d{1,6}-[1-9]\d{0,19}$') { return }
    $path=Join-Path $Folder "$Id\bottleneck-windows.csv"
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 16MB) { return }
    $rows=@(Import-Csv -LiteralPath $path)
    if ($rows.Count -ne 18) { return }
    $sum=@{}
    foreach ($key in $Names) { $sum[$key]=0L }
    $used=0
    for ($i=0; $i -lt 18; $i++) {
        $w=$rows[$i]
        if ($w.StartSecond -cne [string]($i*10)) { return }
        if ($i -eq 17 -and $w.Complete -ceq 'False') { break }
        if ($w.Complete -cne 'True' -or $w.native_present_ok_delta -notmatch '^[1-9][0-9]{0,9}$') { return }
        foreach ($key in $Names) {
            $n=$w.($key+'_delta')
            if ($n -notmatch '^[0-9]{1,15}$') { return }
            $sum[$key]+=[long]$n
        }
        $used++
    }
    [pscustomobject]@{
        Counts=$sum; Used=$used; Seconds=10*$used
        Coverage=$(if ($used -eq 18) { 'Complete' } else { 'Partial' })
    }
}
if ($WindowFunctionsOnly) { return }
function Table25($File) {
    $path=Join-Path $Output $File
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 4MB) { Import-Csv -LiteralPath $path }
}
function Note25($File) {
    $path=Join-Path $Output $File
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 32KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$file=Join-Path $Output 'test28-render.csv'
if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
$meta=Note25 'active-profile.txt'
if ($meta.Generation -ne '28') { return }
$pc=Note25 'patrick-render25.txt'
$totals=@(Table25 'probe-totals.csv')
$replay=@(Table25 'test28-replay.csv')
$drives=@(Table25 'test28-capture.csv')
$enabled=$meta.LocalReuseRequested -eq 'True'
$diagnostic=$meta.CaptureMode -eq 'Diagnostic' -and $meta.ProfileGpu -eq 'True'
$loaded=($enabled -and $pc.Requested -eq 'true' -and $pc.MatchedFile -eq 'true' -and
    $pc.ArchiveRows -match '^[1-9]\d{0,4}$' -and $meta.PCIndexRows -eq $pc.ArchiveRows -and
    $meta.PCIndexHash -match '^[A-F0-9]{64}$' -and $pc.HotPages -match '^[1-9]\d{0,4}$' -and
    [int]$pc.HotPages -le [int]$pc.ArchiveRows -and [int]$pc.ArchiveRows -le 65536 -and
    $pc.ResidentBytes -match '^[1-9]\d{0,7}$' -and
    [int]$pc.ResidentBytes -eq (768*[int]$pc.HotPages) -and $totals.Count -eq 1 -and
    $totals[0].render25_loaded_total -match '^[1-9]\d{0,6}$')
$results=foreach ($row in (Table25 'test28-draws.csv')) {
    if ($row.Segment -notmatch '^Manual\d+-\d+$') { continue }
    $r=@($replay | Where-Object Segment -CEQ $row.Segment)
    $capture=@($drives | Where-Object Segment -CEQ $row.Segment)
    $names=@('render25_bound','render25_invalid','width25_sampled','width25_new_short','width25_invalid',
        'width25_saved_bytes','width25_commands','width25_wide','width25_zero','compute25_hits','compute25_misses',
        'compute25_saved_bytes','static24_verified','static24_page_matches','static24_page_faces','static24_replay')
    $window=Read-PatrickWindows28 $Output $row.Segment $names
    $valid=($null -ne $window -and $capture.Count -eq 1 -and $capture[0].BenchmarkEligible -eq 'True' -and
        $capture[0].ManualComplete -eq 'True' -and $capture[0].Status -eq 'Complete' -and
        $capture[0].Mode -eq $meta.CaptureMode -and $row.Mode -eq $meta.CaptureMode -and
        $row.WindowsSeen -eq '18' -and $row.WindowsUsed -eq [string]$window.Used)
    # Compare-Route counts complete rows too. Require its scope and totals
    # to agree with the independently read prefix before making any claim.
    if ($valid) {
        foreach ($key in $names) {
            if ($row.$key -cne [string]$window.Counts[$key]) { $valid=$false; break }
        }
    }
    $partial=$valid -and $window.Used -eq 17
    $sampleOK=$valid -and $r.Count -eq 1 -and $r[0].PipelineFallbacks -eq '0' -and $r[0].Invalid -eq 'False'
    if ($sampleOK -and $partial) {
        # Static.ps1's replay proof is deliberately full-segment only.
        # Recheck the page/sample balance for this shorter prefix solely
        # for index bindings. Do not promote those samples to full replays.
        $n=$window.Counts
        $sampleOK=($r[0].StaticGeometryRequested -eq 'True' -and $r[0].Requested -eq 'True' -and
            $r[0].CompiledPipelines -match '^[1-9][0-9]{0,8}$' -and $r[0].Pages -eq $pc.ArchiveRows -and
            $r[0].Records -eq $pc.ArchiveRows -and $r[0].CompleteWindows -eq '17' -and $r[0].WindowsSeen -eq '18' -and
            $n.static24_page_matches -le $n.static24_verified -and $n.static24_page_faces -ge $n.static24_page_matches -and
            $n.static24_page_faces -le (128L*$n.static24_page_matches))
    } elseif ($sampleOK) { $sampleOK=$r[0].SampleBalance -eq 'True' }
    $verified=($diagnostic -and $sampleOK -and $loaded -and
        $row.width25_invalid -eq '0' -and $row.render25_invalid -eq '0' -and
        [long]$row.render25_bound -le [long]$row.static24_page_matches -and
        [long]$row.render25_bound -le [long]$row.width25_sampled)
    $status=if (!$valid) { 'Incomplete capture or window counters' }
        elseif (!$enabled) { 'Control' }
        elseif (!$loaded) { 'Local index path unavailable or unverified' }
        elseif (!$diagnostic) { 'Clean run. Readback disabled' }
        elseif (!$verified) { 'Check validation, fallback and sampling counters' }
        elseif ([long]$row.render25_bound) { 'Verified PC buffer and indexed draw arguments' }
        else { 'No verified local bind in sampled draws' }
    if ($partial) { $status="Partial 170/180 s. $status" }
    $bypass=if ($valid -and !$partial -and $r.Count -eq 1 -and
        $r[0].ReplayedDispatches -ceq $row.static24_replay) { $r[0].ReplayedDispatches }
    $counts=if ($valid) { $row }
    [pscustomobject][ordered]@{
        Segment=$row.Segment; Mode=$meta.CaptureMode; Status=$status
        Coverage=$(if ($valid) { $window.Coverage } else { 'Unavailable' })
        ExpectedWindows=18; CompleteWindows=$(if ($valid) { $window.Used })
        CoveredSeconds=$(if ($valid) { $window.Seconds })
        ArchiveRows=$meta.PCIndexRows; ResidentBytes=$pc.ResidentBytes; VerifiedLocalPipeline=$loaded
        ResidentIndexPages=$(if ($loaded) { [int]$pc.HotPages })
        # Historical field is archive-only. The combined count and live
        # vertex path require independent windows in test28-bypass.csv.
        ArchivedFullMeshDispatches=$bypass
        FullMeshDispatchesBypassed=$bypass
        SampledLocalIndexCommands=$(if ($verified) { [long]$row.render25_bound })
        SampledIndexStoresAvoidedBytes=$(if ($verified) { 768L*[long]$row.render25_bound })
        SampledBindingErrors=$counts.render25_invalid; SampledWidthErrors=$counts.width25_invalid
        LiveWidthCommands=$counts.width25_commands
        SampledCommands=$(if ($diagnostic -and $valid) { $counts.width25_sampled })
        SampledNow16Bit=$(if ($diagnostic -and $valid) { $counts.width25_new_short })
        SampledStill32Bit=$(if ($diagnostic -and $valid) { $counts.width25_wide })
        SampledEmpty=$(if ($diagnostic -and $valid) { $counts.width25_zero })
        SampledLogicalWidthReductionBytes=$(if ($diagnostic -and $valid -and $counts.width25_invalid -eq '0') { $counts.width25_saved_bytes })
        DirectPathUnavailable=$counts.render25_no_direct; RequiresWide=$counts.render25_wide
        ExternalInputs=$counts.render25_external; Unkeyable=$counts.render25_bad_key
        ComputeUploadsAvoided=$counts.compute25_hits; ComputeUploadMisses=$counts.compute25_misses
        ComputeUploadBytesAvoided=$counts.compute25_saved_bytes
    }
}
if ($results) { $results | Export-Csv $file -NoTypeInformation -Encoding UTF8 }
