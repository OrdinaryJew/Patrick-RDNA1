# Join only by a unique sampled submission ID. A captured view can be a
# lookup table or animation data. Even an identical set of observed views
# does not prove the shader read them, or that other dependencies were stable.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string]$Cache)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test55-inputs.csv'
$stats=Join-Path $Output 'test55-input-status.csv'
$cross=Join-Path $Output 'test55-input-candidates.csv'
$bankStats=Join-Path $Output 'test55-input-drives.csv'
$device=Join-Path $Output 'patrick-gpu31.txt'
$deviceStats=Join-Path $Output 'test55-gpu-inputs.csv'
$gpuBank=Join-Path $Output 'patrick-gpu32.txt'
$gpuBankStats=Join-Path $Output 'test55-gpu-bank.csv'
$gates=Join-Path $Output 'test55-input-gates.csv'
$siteReport=Join-Path $Output 'test55-input-sites.csv'
$sets=Join-Path $Output 'test55-input-sets.csv'
$drives33=Join-Path $Output 'test55-input-set-drives.csv'
$topology34=Join-Path $Output 'test55-input-topology.csv'
$lanes34=Join-Path $Output 'test55-input-blocks.csv'
foreach ($p in $topology34,$lanes34,$dest,$stats,$cross,$bankStats,$deviceStats,$gpuBankStats,$gates,$siteReport,$sets,$drives33) {
    if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '55' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
# Probe totals include startup. These causes overlap; dividing their sum
# by offers would overstate the number of distinct rejected commands.
function Write-InputGates33 {
    $source=Join-Path $Output 'probe-totals.csv'
    if (![IO.File]::Exists($source) -or [IO.FileInfo]::new($source).Length -gt 1MB) { return }
    $sample=@(Import-Csv -LiteralPath $source)
    if ($sample.Count -ne 1) { return }
    $keys=@('geometry30_offered','geometry30_indirect','geometry31_heap','geometry31_memory',
        'geometry31_lists','geometry31_tables','geometry31_table_slot1','input31_candidates',
        'input31_scheduled','input31_busy','input31_unavailable','input31_retired',
        'input31_unique','input31_repeat','input31_dropped','input31_budget',
        'input32_not_held','input32_range','input32_compute','input32_slab_failed','input32_uploaded',
        'input32_fed','input32_shared','input32_owned','input32_paired','input32_unpaired',
        'input32_bank_rotated','input32_bank_freed','input32_stored','input32_reused',
        'input32_store_failed','input32_targeted','input33_planned','input33_five_views',
        'input33_partial','input33_extra_scheduled','input33_extra_paired',
        'input33_wrong_draw','input33_site_duplicate','input33_bytes',
        'input34_cpu_target_rows','input34_cpu_target_bytes','input34_cpu_other_rows','input34_cpu_other_bytes',
        'input34_cpu_deferred','input34_cpu_avoided_bytes','input34_cpu_kept_bytes','input34_cpu_target_full')
    $v=@{}
    foreach ($key in $keys) {
        $value=$sample[0].($key+'_total')
        if ($value -cnotmatch '^[0-9]{1,16}$') { return }
        $v[$key]=[long]$value
    }
    $rejected=$v.geometry30_indirect
    $ok=$rejected -le $v.geometry30_offered -and $v.geometry31_table_slot1 -le $v.geometry31_tables
    foreach ($count in $v.geometry31_heap,$v.geometry31_memory,$v.geometry31_lists,$v.geometry31_tables) {
        if ($count -gt $rejected) { $ok=$false }
    }
    $balanced=($v.input31_scheduled+$v.input31_busy+$v.input31_unavailable+$v.input31_budget -eq $v.input31_candidates)
    # These counters are sampled separately. Keep residuals visible even
    # when a capture ends between two increments or before workers drain.
    $rejectDelta=$v.input31_unavailable-($v.input32_not_held+$v.input32_range+
        $v.input32_compute+$v.input32_slab_failed)
    $sourceDelta=$v.input31_scheduled-($v.input32_uploaded+$v.input32_fed+
        $v.input32_shared+$v.input32_owned)
    $retiredDelta=$v.input31_retired-($v.input32_paired+$v.input32_unpaired)
    [pscustomobject][ordered]@{
        Scope='Session'; Offered=$v.geometry30_offered; IndirectRejected=$rejected
        CausesOverlap=$true; CausesConsistent=$ok
        HeapOrWalks=$v.geometry31_heap; MemoryOrStructures=$v.geometry31_memory
        Lists=$v.geometry31_lists; Tables=$v.geometry31_tables; TableSlot1Srv=$v.geometry31_table_slot1
        TableSlot1PctOfRejected=$(if ($ok -and $rejected) { [Math]::Round(100.0*$v.geometry31_table_slot1/$rejected,3) })
        CandidateViews=$v.input31_candidates; SchedulingBalanced=$balanced; Scheduled=$v.input31_scheduled
        ListBusy=$v.input31_busy; Unavailable=$v.input31_unavailable; BudgetLimited=$v.input31_budget
        Retired=$v.input31_retired; UniqueContents=$v.input31_unique; RepeatContents=$v.input31_repeat
        WorkerDropsOrErrors=$v.input31_dropped; TargetedSurveys=$v.input32_targeted
        PlannedSurveys=$v.input33_planned; FiveDescriptors=$v.input33_five_views
        PartialDescriptors=$v.input33_partial; ExtraScheduled=$v.input33_extra_scheduled
        ExtraPaired=$v.input33_extra_paired; RecordingOwnedByOtherDraw=$v.input33_wrong_draw
        DuplicateSite=$v.input33_site_duplicate; ScheduledBytes=$v.input33_bytes
        TargetNewCpuViews=$v.input34_cpu_target_rows; TargetNewCpuBytes=$v.input34_cpu_target_bytes
        OtherNewCpuViews=$v.input34_cpu_other_rows; OtherNewCpuBytes=$v.input34_cpu_other_bytes
        UnrelatedDeferredAttempts=$v.input34_cpu_deferred; DeferredRequestBytes=$v.input34_cpu_avoided_bytes
        CpuFileBytesAtOpen=$v.input34_cpu_kept_bytes; TargetBankFull=$v.input34_cpu_target_full
        NotHeld=$v.input32_not_held; InvalidRange=$v.input32_range; ComputeList=$v.input32_compute
        StagingFailed=$v.input32_slab_failed; UnavailableResidual=$rejectDelta
        Uploaded=$v.input32_uploaded; FedHeap=$v.input32_fed; SharedSlice=$v.input32_shared
        OtherOwned=$v.input32_owned; ScheduledResidual=$sourceDelta
        TilePaired=$v.input32_paired; TileUnpaired=$v.input32_unpaired; RetiredResidual=$retiredDelta
        DiagnosticBankRollovers=$v.input32_bank_rotated; ReclaimedBytes=$v.input32_bank_freed
        GpuRecordsCreated=$v.input32_stored; GpuRecordHits=$v.input32_reused
        StorageOrReportIssues=$v.input32_store_failed; AuthorizesReplay=$false
    } | Export-Csv -LiteralPath $gates -NoTypeInformation
    Write-Host "Patrick GPU input observations    Session    Scheduled $($v.input31_scheduled)    Retired $($v.input31_retired)    Repeated $($v.input31_repeat)"
}
try { Write-InputGates33 } catch { Write-Warning 'Could not summarize GPU input counters.' }
$receipt=Join-Path $Output 'test55-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
$manifest=Join-Path $Output 'patrick-input27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB -or
    ![IO.File]::Exists($manifest) -or [IO.FileInfo]::new($manifest).Length -gt 24MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test55.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }

# Hold the command log read-only for both scans. Reuse the existing exact
# GPU witness validator before associating any views with a segment.
$lock=[IO.File]::Open($raw,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    $study=[Patrick.Test55.InputStudy]::Open($manifest,$raw)
    if (!$study) { Write-Warning 'Missing or inconsistent Patrick input evidence.'; return }
    if ([IO.File]::Exists($device)) {
        try {
            if (!$study.LoadGpu($device)) { Write-Warning 'GPU input observations are incomplete or inconsistent.' }
            elseif ([IO.File]::Exists($gpuBank)) {
                if (!$study.LoadBank33($gpuBank,$gpuBankStats)) { Write-Warning 'GPU bank metadata is incomplete or inconsistent.' }
                else {
                    $b=Import-Csv -LiteralPath $gpuBankStats
                    Write-Host "Patrick Assets    GPU input records    New $($b.NewlyStored)    From prior launches $($b.PriorLaunchRecords)    Repeats this launch $($b.SameLaunchRepeats)"
                }
            }
        } catch { Write-Warning 'GPU input observations unavailable.' }
    }
    foreach ($d in $drives) {
        $id=$d.Segment
        if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
            $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
            @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
        $file=Join-Path $Output "$id\capture-clock.txt"
        if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 64KB) { continue }
        $clock=Get-Content -LiteralPath $file -Raw | ConvertFrom-StringData
        if ($clock.Marked -ne 'True' -or $clock.Scene -cne $id.Split('-')[0] -or $clock.RequestedSeconds -ne '180') { continue }
        try {
            $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
            $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
        } catch { continue }
        if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
        $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
        try {
            $ms=$start.ToUnixTimeMilliseconds()
            if (![Patrick.Test55.Indirect]::Run($raw,$tmp,$id,$ms)) { continue }
            $note=$study.Join($id,$ms)
            Write-Host "Patrick Inputs    $id    $note"
        } finally { [IO.File]::Delete($tmp) }
    }
    $study.Save($dest,$stats)
    try { $study.SaveGpu($deviceStats) } catch { Write-Warning 'Could not save GPU input observations.' }
    try { $study.SaveSites33($siteReport) } catch { Write-Warning 'Could not save input site observations.' }
    # Never derive a local path from the uploaded record IDs. Only the
    # launcher's selected cache can own the next comparison snapshot.
    if ($Cache -and [IO.Path]::IsPathRooted($Cache) -and
        (Split-Path $Cache -Leaf) -cmatch '\Alocal-[a-f0-9]{12}\z' -and
        $meta.CacheGeneration -ceq (Split-Path $Cache -Leaf) -and
        $meta.Native -cmatch '\A[a-f0-9]{40}\z' -and $meta.LocalReuseRequested -eq 'True' -and $meta.CoarseGpu -eq 'False') {
        . "$PSScriptRoot\..\test1\Storage.ps1"
        $dir=Join-Path $Cache 'PatrickGeometry24\Input27-v1'
        $bank=Join-Path $dir 'records.bin'
        $index=Join-Path $dir 'observations29.index'
        foreach ($path in $bank,$index,$cross,$bankStats) { Assert-PlainPath $path }
        $note=$study.Compare($bank,$index,$meta.Native,$cross,$bankStats)
        if ($note) { Write-Host "Patrick CPU inputs    $note" }
        $deviceFile=Join-Path $dir 'records-gpu32.bin'
        $combinedIndex=Join-Path $dir 'observations33.index'
        foreach ($path in $deviceFile,$combinedIndex,$sets,$drives33) { Assert-PlainPath $path }
        $note=$study.CompareJoint33($bank,$deviceFile,$combinedIndex,$meta.Native,$sets,$drives33)
        if ($note) { Write-Host "Patrick five-site study    $note" }
        $history34=Join-Path $dir 'topology34.index'
        foreach ($path in $history34,$topology34,$lanes34) { Assert-PlainPath $path }
        try {
            $status34=$study.Compare34($bank,$deviceFile,$history34,$meta.Native,$topology34,$lanes34)
            if ($status34) { Write-Host "Patrick topology study    $status34    Observation only" }
        } catch {
            Write-Warning 'Topology comparison unavailable. Keep the prior input study and check local bank integrity.'
        }
    }
} finally { $lock.Dispose() }
