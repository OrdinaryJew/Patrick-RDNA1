# Keep whole-dispatch replays, shared output, empty commands and index
# reuse in different columns. The last two are sample counts only.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test26-bypass.csv'
$fields=Join-Path $Output 'test26-fields.csv'
foreach ($file in $dest,$fields) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '26' -or $meta.LocalReuseRequested -notin 'True','False') { return }
$enabled=$meta.LocalReuseRequested -eq 'True'
$profiled=$enabled -and $meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -eq 'Diagnostic'
function Read-Bypass26([string]$File,[long]$Max=4MB) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le $Max) { Import-Csv -LiteralPath $File }
}
$drives=@(Read-Bypass26 "$Output\test26-capture.csv" 1MB)
$render=@(Read-Bypass26 "$Output\test26-render.csv")
$totals=@(Read-Bypass26 "$Output\probe-totals.csv")
$names=@('bypass26_predicated','bypass26_direct','bypass26_indirect','bypass26_draw_predicated',
    'bypass26_zero','bypass26_nonzero','bypass26_invalid','local26_extended','local26_deep',
    'local26_table_hits','local26_table_misses','local26_table_bytes','bypass26_groups','static24_replay',
    'width25_sampled','width25_zero','width25_invalid','render25_bound','render25_invalid','static24_draws')
$results=foreach ($item in $drives) {
    $id=$item.Segment
    if ($id -cnotmatch '^Manual\d{1,6}-[1-9]\d{0,19}$' -or $item.BenchmarkEligible -ne 'True' -or
        $item.ManualComplete -ne 'True' -or $item.Status -ne 'Complete' -or $item.Mode -ne $meta.CaptureMode -or
        @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $windows=@(Read-Bypass26 "$Output\$id\bottleneck-windows.csv" 16MB)
    $r=@($render | Where-Object Segment -CEQ $id)
    $v=@{}
    $valid=$windows.Count -eq 18
    foreach ($key in $names) { $v[$key]=0L }
    foreach ($w in $windows) {
        if ($w.Complete -ne 'True' -or $w.native_present_ok_delta -notmatch '^[1-9]\d{0,9}$') { $valid=$false; break }
        foreach ($key in $names) {
            $n=$w.($key+'_delta')
            if ($n -notmatch '^\d{1,15}$') { $valid=$false; break }
            $v[$key]+=[long]$n
        }
    }
    if (!$valid) {
        Write-Warning "No complete 18-window bypass evidence for $id."
        continue
    }
    $consistent=$v.bypass26_direct -le $v.bypass26_groups -and
        $v.static24_replay+$v.bypass26_direct+$v.bypass26_indirect -le $v.static24_draws -and
        ($enabled -or !($v.static24_replay+$v.bypass26_direct+$v.bypass26_indirect+$v.bypass26_predicated+$v.bypass26_draw_predicated))
    $samples=$v.bypass26_zero+$v.bypass26_nonzero
    $gate=$profiled -and $consistent -and $v.bypass26_predicated -gt 0 -and $samples -gt 0 -and
        !$v.bypass26_invalid -and !$v.width25_invalid -and $v.bypass26_zero -eq $v.width25_zero -and
        $samples -eq $v.width25_sampled
    $bank=$totals.Count -eq 1 -and $totals[0].local26_enabled_total -match '^[1-9]\d*$' -and
        $r.Count -eq 1 -and $r[0].VerifiedLocalPipeline -eq 'True'
    $bound=$gate -and $bank -and !$v.render25_invalid -and
        $r[0].SampledLocalIndexCommands -match '^\d+$' -and [long]$r[0].SampledLocalIndexCommands -eq $v.render25_bound -and
        $v.local26_deep -le $v.local26_extended -and $v.local26_extended -le $v.render25_bound -and
        $v.render25_bound -le $v.bypass26_nonzero
    $status=if (!$consistent) { 'Counter conflict' } elseif (!$enabled) { 'Control' }
        elseif (!$profiled) { 'Clean drive, no GPU readback' }
        elseif (!$gate) { 'Incomplete or conflicting count samples' }
        elseif (!$bound) { 'Count verified, check index evidence' } else { 'Verified samples' }
    Write-Host "Patrick Mesh    $id    $status"
    if ($consistent -and $enabled) {
        Write-Host "  Known nonempty mesh dispatches bypassed    $($v.static24_replay+$v.bypass26_direct)"
        Write-Host "  Archived full dispatches    $($v.static24_replay)    Shared direct outputs    $($v.bypass26_direct)    Shared indirect outputs    $($v.bypass26_indirect)"
    }
    if ($gate) { Write-Host "  Sampled empty mesh commands suppressed    $($v.bypass26_zero)/$samples    No vertex work credited" }
    if ($bound) { Write-Host "  Verified local index commands    $($v.render25_bound)    Beyond previous two rows    $($v.local26_extended)" }
    [pscustomobject][ordered]@{
        Segment=$id; Mode=$meta.CaptureMode; Status=$status; LocalEnabled=$enabled; Windows=$windows.Count
        OrderedCommands=$v.static24_draws
        ArchivedFullMeshDispatches=$(if ($consistent) { $v.static24_replay })
        SameBatchDirectDispatchesBypassed=$(if ($consistent) { $v.bypass26_direct })
        SameBatchDirectGroupsBypassed=$(if ($consistent) { $v.bypass26_groups })
        SameBatchIndirectCommandsBypassed=$(if ($consistent) { $v.bypass26_indirect })
        KnownNonemptyDispatchesBypassed=$(if ($consistent) { $v.static24_replay+$v.bypass26_direct })
        CountGatedMeshCommands=$v.bypass26_predicated; CountGatedDraws=$v.bypass26_draw_predicated
        SampledEmptyDispatchesSuppressed=$(if ($gate) { $v.bypass26_zero })
        SampledNonemptyDispatchesPassed=$(if ($gate) { $v.bypass26_nonzero })
        CountMismatches=$(if ($profiled) { $v.bypass26_invalid })
        SampledPCIndexCommands=$(if ($bound) { $v.render25_bound })
        SampledBeyondTop2=$(if ($bound) { $v.local26_extended })
        SampledBeyondTop128=$(if ($bound) { $v.local26_deep })
        ResidentIndexPages=$(if ($bank) { $r[0].ResidentIndexPages })
        SessionBankBytesIncludingDirectory=$(if ($bank) { $totals[0].local26_bytes_total })
        TableUploadHits=$v.local26_table_hits; TableUploadMisses=$v.local26_table_misses
        TableUploadBytesAvoided=$v.local26_table_bytes
    }
}
if ($results) { $results | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 }
if (!$profiled) { return }
$source=Join-Path $Output 'patrick-geometry26.txt'
if (![IO.File]::Exists($source) -or [IO.FileInfo]::new($source).Length -gt 12MB) { return }
$all=@()
foreach ($row in $results) {
    $segment=$row.Segment
    $clock=Get-Content -LiteralPath "$Output\$segment\capture-clock.txt" -Raw | ConvertFrom-StringData
    if ($clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or $clock.Scene -cne $segment.Split('-')[0]) { continue }
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$culture)
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$culture)
    if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    if (!('Patrick.Test26.Fields' -as [type])) { Add-Type -Path "$PSScriptRoot\Fields.cs" -ErrorAction Stop }
    $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
    try {
        [Patrick.Test26.Fields]::Run($source,$tmp,$segment,$start.ToUnixTimeMilliseconds())
        if ([IO.File]::Exists($tmp)) { $all+=@(Import-Csv -LiteralPath $tmp) }
    } finally { [IO.File]::Delete($tmp) }
}
if ($all) { $all | Export-Csv -LiteralPath $fields -NoTypeInformation -Encoding UTF8 }
