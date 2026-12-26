# Use one unit per column. A matching page, a submitted indirect command,
# and a direct mesh shader bypass have different meanings.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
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
$file=Join-Path $Output 'test27-render.csv'
if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
$meta=Note25 'active-profile.txt'
if ($meta.Generation -ne '27') { return }
$pc=Note25 'patrick-render25.txt'
$totals=@(Table25 'probe-totals.csv')
$replay=@(Table25 'test27-replay.csv')
$drives=@(Table25 'test27-capture.csv')
$enabled=$meta.LocalReuseRequested -eq 'True'
$diagnostic=$meta.CaptureMode -eq 'Diagnostic' -and $meta.ProfileGpu -eq 'True'
$loaded=($enabled -and $pc.Requested -eq 'true' -and $pc.MatchedFile -eq 'true' -and
    $pc.ArchiveRows -match '^[1-9]\d{0,4}$' -and $meta.PCIndexRows -eq $pc.ArchiveRows -and
    $meta.PCIndexHash -match '^[A-F0-9]{64}$' -and $pc.HotPages -match '^[1-9]\d{0,4}$' -and
    [int]$pc.HotPages -le [int]$pc.ArchiveRows -and [int]$pc.ArchiveRows -le 65536 -and
    $pc.ResidentBytes -match '^[1-9]\d{0,7}$' -and
    [int]$pc.ResidentBytes -eq (768*[int]$pc.HotPages) -and $totals.Count -eq 1 -and
    $totals[0].render25_loaded_total -match '^[1-9]\d{0,6}$')
$results=foreach ($row in (Table25 'test27-draws.csv')) {
    if ($row.Segment -notmatch '^Manual\d+-\d+$') { continue }
    $r=@($replay | Where-Object Segment -CEQ $row.Segment)
    $capture=@($drives | Where-Object Segment -CEQ $row.Segment)
    $complete=($capture.Count -eq 1 -and $capture[0].BenchmarkEligible -eq 'True' -and
        $capture[0].ManualComplete -eq 'True' -and $capture[0].Status -eq 'Complete' -and
        $row.WindowsUsed -match '^[1-9]\d*$' -and $row.WindowsSeen -eq $row.WindowsUsed)
    $valid=$complete
    foreach ($field in 'render25_bound','render25_invalid','width25_sampled','width25_new_short','width25_invalid',
        'width25_saved_bytes','width25_commands','width25_wide','width25_zero','compute25_hits','compute25_misses',
        'compute25_saved_bytes','static24_verified','static24_page_matches') {
        if ($row.$field -notmatch '^\d{1,16}$') { $valid=$false }
    }
    $verified=($diagnostic -and $valid -and $loaded -and $r.Count -eq 1 -and
        $r[0].PipelineFallbacks -eq '0' -and $r[0].Invalid -eq 'False' -and $r[0].SampleBalance -eq 'True' -and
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
    $bypass=if ($complete -and $r.Count -eq 1 -and $r[0].ReplayedDispatches -match '^\d+$') { $r[0].ReplayedDispatches }
    [pscustomobject][ordered]@{
        Segment=$row.Segment; Mode=$meta.CaptureMode; Status=$status; CompleteWindows=$row.WindowsUsed
        ArchiveRows=$meta.PCIndexRows; ResidentBytes=$pc.ResidentBytes; VerifiedLocalPipeline=$loaded
        ResidentIndexPages=$(if ($loaded) { [int]$pc.HotPages })
        # Historical field is archive-only. The combined count and live
        # vertex path require independent windows in test27-bypass.csv.
        ArchivedFullMeshDispatches=$bypass
        FullMeshDispatchesBypassed=$bypass
        SampledLocalIndexCommands=$(if ($verified) { [long]$row.render25_bound })
        SampledIndexStoresAvoidedBytes=$(if ($verified) { 768L*[long]$row.render25_bound })
        SampledBindingErrors=$row.render25_invalid; SampledWidthErrors=$row.width25_invalid
        LiveWidthCommands=$row.width25_commands
        SampledCommands=$(if ($diagnostic) { $row.width25_sampled })
        SampledNow16Bit=$(if ($diagnostic) { $row.width25_new_short })
        SampledStill32Bit=$(if ($diagnostic) { $row.width25_wide })
        SampledEmpty=$(if ($diagnostic) { $row.width25_zero })
        SampledLogicalWidthReductionBytes=$(if ($diagnostic -and $row.width25_invalid -eq '0') { $row.width25_saved_bytes })
        DirectPathUnavailable=$row.render25_no_direct; RequiresWide=$row.render25_wide
        ExternalInputs=$row.render25_external; Unkeyable=$row.render25_bad_key
        ComputeUploadsAvoided=$row.compute25_hits; ComputeUploadMisses=$row.compute25_misses
        ComputeUploadBytesAvoided=$row.compute25_saved_bytes
    }
}
if ($results) { $results | Export-Csv $file -NoTypeInformation -Encoding UTF8 }
