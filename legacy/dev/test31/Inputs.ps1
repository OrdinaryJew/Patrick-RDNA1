# Join only by a unique sampled submission ID. A captured view can be a
# lookup table or animation data. Even an identical set of observed views
# does not prove the shader read them, or that other dependencies were stable.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string]$Cache)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test31-inputs.csv'
$stats=Join-Path $Output 'test31-input-status.csv'
$cross=Join-Path $Output 'test31-input-candidates.csv'
$bankStats=Join-Path $Output 'test31-input-drives.csv'
$device=Join-Path $Output 'patrick-gpu31.txt'
$deviceStats=Join-Path $Output 'test31-gpu-inputs.csv'
$gates=Join-Path $Output 'test31-input-gates.csv'
foreach ($p in $dest,$stats,$cross,$bankStats,$deviceStats,$gates) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '31' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
# Probe totals include startup. These causes overlap; dividing their sum
# by offers would overstate the number of distinct rejected commands.
function Write-InputGates31 {
    $source=Join-Path $Output 'probe-totals.csv'
    if (![IO.File]::Exists($source) -or [IO.FileInfo]::new($source).Length -gt 1MB) { return }
    $sample=@(Import-Csv -LiteralPath $source)
    if ($sample.Count -ne 1) { return }
    $keys=@('geometry30_offered','geometry30_indirect','geometry31_heap','geometry31_memory',
        'geometry31_lists','geometry31_tables','geometry31_table_slot1','input31_candidates',
        'input31_scheduled','input31_busy','input31_unavailable','input31_retired',
        'input31_unique','input31_repeat','input31_dropped','input31_budget')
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
    [pscustomobject][ordered]@{
        Scope='Session'; Offered=$v.geometry30_offered; IndirectRejected=$rejected
        CausesOverlap=$true; CausesConsistent=$ok
        HeapOrWalks=$v.geometry31_heap; MemoryOrStructures=$v.geometry31_memory
        Lists=$v.geometry31_lists; Tables=$v.geometry31_tables; TableSlot1Srv=$v.geometry31_table_slot1
        TableSlot1PctOfRejected=$(if ($ok -and $rejected) { [Math]::Round(100.0*$v.geometry31_table_slot1/$rejected,3) })
        CandidateViews=$v.input31_candidates; SchedulingBalanced=$balanced; Scheduled=$v.input31_scheduled
        ListBusy=$v.input31_busy; Unavailable=$v.input31_unavailable; BudgetLimited=$v.input31_budget
        Retired=$v.input31_retired; UniqueContents=$v.input31_unique; RepeatContents=$v.input31_repeat
        WorkerDropsOrErrors=$v.input31_dropped; AuthorizesReplay=$false
    } | Export-Csv -LiteralPath $gates -NoTypeInformation
    Write-Host "Patrick GPU input observations    Session    Scheduled $($v.input31_scheduled)    Retired $($v.input31_retired)    Repeated $($v.input31_repeat)"
}
try { Write-InputGates31 } catch { Write-Warning 'Could not summarize GPU input counters.' }
$receipt=Join-Path $Output 'test31-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
$manifest=Join-Path $Output 'patrick-input27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB -or
    ![IO.File]::Exists($manifest) -or [IO.FileInfo]::new($manifest).Length -gt 24MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test31.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }

# Hold the command log read-only for both scans. Reuse the existing exact
# GPU witness validator before associating any views with a segment.
$lock=[IO.File]::Open($raw,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    $study=[Patrick.Test31.InputStudy]::Open($manifest,$raw)
    if (!$study) { Write-Warning 'Missing or inconsistent Patrick input evidence.'; return }
    if ([IO.File]::Exists($device)) {
        try {
            if (!$study.LoadGpu($device)) { Write-Warning 'GPU input observations are incomplete or inconsistent.' }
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
            if (![Patrick.Test31.Indirect]::Run($raw,$tmp,$id,$ms)) { continue }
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
