# Join only by a unique sampled submission ID. A captured view can be a
# lookup table or animation data. Even an identical set of observed views
# does not prove the shader read them, or that other dependencies were stable.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string]$Cache)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test32-inputs.csv'
$stats=Join-Path $Output 'test32-input-status.csv'
$cross=Join-Path $Output 'test32-input-candidates.csv'
$bankStats=Join-Path $Output 'test32-input-drives.csv'
$device=Join-Path $Output 'patrick-gpu31.txt'
$deviceStats=Join-Path $Output 'test32-gpu-inputs.csv'
$gpuBank=Join-Path $Output 'patrick-gpu32.txt'
$gpuBankStats=Join-Path $Output 'test32-gpu-bank.csv'
$gates=Join-Path $Output 'test32-input-gates.csv'
foreach ($p in $dest,$stats,$cross,$bankStats,$deviceStats,$gpuBankStats,$gates) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '32' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
# Probe totals include startup. These causes overlap; dividing their sum
# by offers would overstate the number of distinct rejected commands.
function Write-InputGates32 {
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
        'input32_store_failed','input32_targeted')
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
# InputStudy.LoadGpu first validates the complete GPU survey stream,
# including content ordering and full-view byte sizes. The companion log
# must match row for row. Only a first bank hit marked Reused proves a
# complete byte comparison against an earlier launch. A session repeat
# may instead refer to data stored earlier in this same recording.
function Write-InputBank32 {
    if (![IO.File]::Exists($gpuBank) -or [IO.FileInfo]::new($gpuBank).Length -gt 2MB) { return }
    $survey=[IO.File]::OpenText($device)
    $metadata=$null
    try {
        $metadata=[IO.File]::OpenText($gpuBank)
        if (!$metadata.BaseStream.Length) { return }
        [void]$metadata.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($metadata.BaseStream.ReadByte() -ne 10) { return }
        [void]$metadata.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($survey.ReadLine() -cne 'InputId,Slot,Dword,Bytes,ContentId,Repeat' -or
            $metadata.ReadLine() -cne 'InputId,Slot,Dword,Bytes,ContentId,Status,RecordId,Repeat') { return }
        $counts=@{Stored=0; Reused=0; Repeat=0; Unpaired=0; Full=0; Collision=0; Unavailable=0}
        $payload=@{Stored=0L; Reused=0L; Repeat=0L}
        $byContent=@{}
        $byRecord=@{}
        $rows=0
        while (!$metadata.EndOfStream) {
            $line=$metadata.ReadLine()
            $rows++
            if ($rows -gt 16384 -or $line.Length -gt 128) { return }
            $v=$line.Split(',')
            if ($v.Count -ne 8 -or $v[5] -cnotin @('Stored','Reused','Repeat','Unpaired','Full','Collision','Unavailable') -or
                $v[6] -cnotmatch '\A[0-9a-f]{16}\z') { return }
            $reference=$survey.ReadLine()
            if (!$reference -or $reference -cne (($v[0..4] -join ',')+','+$v[7])) { return }
            $status=$v[5]
            $key=$v[6]
            $content=$v[4]
            $counts[$status]++
            if (!$payload.ContainsKey($status)) {
                if ($key -cne '0000000000000000') { return }
                continue
            }
            if ($key -cnotmatch '\A[89a-f]') { return }
            if ($status -ceq 'Repeat') {
                if ($byRecord[$key] -cne $content -or $byContent[$content] -cne $key) { return }
            } else {
                if ($byRecord.ContainsKey($key) -or $byContent.ContainsKey($content)) { return }
                $byRecord[$key]=$content
                $byContent[$content]=$key
            }
            $payload[$status]+=[long]$v[3]
        }
        if (!$survey.EndOfStream -or !$rows) { return }
        [pscustomobject][ordered]@{
            Scope='Session'; Rows=$rows; PairedRows=($rows-$counts.Unpaired); UnpairedRows=$counts.Unpaired
            DistinctRecords=$byRecord.Count; NewlyStored=$counts.Stored; NewlyStoredBytes=$payload.Stored
            PriorLaunchRecords=$counts.Reused; PriorLaunchBytes=$payload.Reused
            SameLaunchRepeats=$counts.Repeat; SameLaunchRepeatBytes=$payload.Repeat
            Full=$counts.Full; Unavailable=$counts.Unavailable; Collisions=$counts.Collision
            AuthorizesReplay=$false
        } | Export-Csv -LiteralPath $gpuBankStats -NoTypeInformation
        Write-Host "Patrick Assets    GPU input records    New $($counts.Stored)    From prior launches $($counts.Reused)    Repeats this launch $($counts.Repeat)"
    } finally {
        if ($metadata) { $metadata.Dispose() }
        $survey.Dispose()
    }
}
try { Write-InputGates32 } catch { Write-Warning 'Could not summarize GPU input counters.' }
$receipt=Join-Path $Output 'test32-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
$manifest=Join-Path $Output 'patrick-input27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB -or
    ![IO.File]::Exists($manifest) -or [IO.FileInfo]::new($manifest).Length -gt 24MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test32.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }

# Hold the command log read-only for both scans. Reuse the existing exact
# GPU witness validator before associating any views with a segment.
$lock=[IO.File]::Open($raw,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    $study=[Patrick.Test32.InputStudy]::Open($manifest,$raw)
    if (!$study) { Write-Warning 'Missing or inconsistent Patrick input evidence.'; return }
    if ([IO.File]::Exists($device)) {
        try {
            if (!$study.LoadGpu($device)) { Write-Warning 'GPU input observations are incomplete or inconsistent.' }
            elseif ([IO.File]::Exists($gpuBank)) {
                Write-InputBank32
                if (![IO.File]::Exists($gpuBankStats)) { Write-Warning 'GPU bank metadata is incomplete or inconsistent.' }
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
            if (![Patrick.Test32.Indirect]::Run($raw,$tmp,$id,$ms)) { continue }
            $note=$study.Join($id,$ms)
            Write-Host "Patrick Inputs    $id    $note"
        } finally { [IO.File]::Delete($tmp) }
    }
    $study.Save($dest,$stats)
    try { $study.SaveGpu($deviceStats) } catch { Write-Warning 'Could not save GPU input observations.' }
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
        if ($note) { Write-Host "Patrick Inputs    $note" }
    }
} finally { $lock.Dispose() }
