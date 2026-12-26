# Direct-vertex draws still evaluate triangle and vertex math. Only the
# mesh compute dispatch is omitted. Replays and shared outputs are separate.
# GPU completion samples concern index use and count gates only.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test31-bypass.csv'
$fields=Join-Path $Output 'test31-fields.csv'
foreach ($file in $dest,$fields) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '31' -or $meta.LocalReuseRequested -notin 'True','False') { return }
$enabled=$meta.LocalReuseRequested -eq 'True'
$direct=$enabled -and $meta.DirectVertexRequested -ne 'False'
$profiled=$enabled -and $meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -eq 'Diagnostic'
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly
function Read-Bypass26([string]$File,[long]$Max=4MB) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le $Max) { Import-Csv -LiteralPath $File }
}
$drives=@(Read-Bypass26 "$Output\test31-capture.csv" 1MB)
$render=@(Read-Bypass26 "$Output\test31-render.csv")
$totals=@(Read-Bypass26 "$Output\probe-totals.csv")
# Pipeline creation can precede the manual drive. Keep these at session
# scope, including failures, even when the corresponding window deltas are zero.
$session=@{}
foreach ($stage in 'candidates','translate_fail','interface_fail','validation_fail','ready') {
    if ($totals.Count -eq 1) {
        $value=$totals[0].('render27_'+$stage+'_total')
        if ($value -match '^\d{1,15}$') { $session[$stage]=[long]$value }
    }
}
# Later pipeline creation stages and in-flight work have no reason code.
# Missing inputs or conflicting totals should never imply zero failures.
$unattributed=if ($session.Count -eq 5) {
    $difference=$session.candidates-($session.translate_fail+$session.interface_fail+$session.validation_fail+$session.ready)
    if ($difference -ge 0) { $difference }
}
if ($enabled -and $null -ne $unattributed) {
    Write-Host "  Vertex pipelines ready this session    $($session.ready) of $($session.candidates) candidates"
    Write-Host "  Pipeline failures    Translation $($session.translate_fail)    Interface $($session.interface_fail)    Validation $($session.validation_fail)    Unclassified candidates $unattributed"
}
$names=@('bypass26_predicated','bypass26_direct','bypass26_indirect','bypass26_draw_predicated',
    'bypass26_zero','bypass26_nonzero','bypass26_invalid','local26_extended','local26_deep',
    'local26_table_hits','local26_table_misses','local26_table_bytes','bypass26_groups','static24_replay',
    'width25_sampled','width25_zero','width25_invalid','render25_bound','render25_invalid','static24_draws',
    'render27_offers','render27_limit','render27_bind_fail','render27_draws','render27_corners')
$results=foreach ($item in $drives) {
    $id=$item.Segment
    if ($id -cnotmatch '^Manual\d{1,6}-[1-9]\d{0,19}$' -or $item.BenchmarkEligible -ne 'True' -or
        $item.ManualComplete -ne 'True' -or $item.Status -ne 'Complete' -or $item.Mode -ne $meta.CaptureMode -or
        @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $window=Read-PatrickWindows28 $Output $id $names
    if (!$window) {
        Write-Warning "Missing, out-of-order or invalid bypass windows for $id. Retaining session counts."
        continue
    }
    $schedule=Read-PatrickWindows28 $Output $id @('render31_queued','render31_emitted','render31_immediate','render31_state_reuse','render31_unsafe','render31_units')
    $recorded=$null
    if ($schedule -and $schedule.Used -eq $window.Used) { $recorded=$schedule.Counts }
    $r=@($render | Where-Object Segment -CEQ $id)
    $v=$window.Counts
    $partial=$window.Used -eq 17
    $consistent=$v.bypass26_direct -le $v.bypass26_groups -and
        $v.static24_replay+$v.bypass26_direct+$v.bypass26_indirect -le $v.static24_draws -and
        ($enabled -or !($v.static24_replay+$v.bypass26_direct+$v.bypass26_indirect+$v.bypass26_predicated+$v.bypass26_draw_predicated))
    # A successful direct draw is recorded before the ordered mesh path.
    # Its offers include failed and limited attempts which can fall back.
    # Never compare the combined count or all offers against static24_draws.
    $vertexOK=$v.render27_offers -eq ($v.render27_draws+$v.render27_limit+$v.render27_bind_fail) -and
        $v.render27_corners%3 -eq 0 -and $v.render27_corners -ge 3L*$v.render27_draws -and
        $v.render27_corners -le 384L*$v.render27_draws -and ($direct -or !($v.render27_draws+$v.render27_offers))
    $known=if ($consistent -and $vertexOK) { $v.static24_replay+$v.bypass26_direct+$v.render27_draws }
    # Independently retired GPU zones can coalesce adjacent commands.
    # Report the mean across all timed frames. Never infer avoided time.
    $zone=$null
    if (!$partial -and $profiled -and $vertexOK -and $v.render27_draws) {
        $stats=@(Read-Bypass26 "$Output\$id\gpu-summary.csv" 64KB)
        if ($stats.Count -eq 1 -and $stats[0].TimingStatus -ceq 'OK' -and
            $stats[0].LostMarks -ceq '0' -and $stats[0].Frames -match '^[1-9]\d{0,6}$' -and
            $stats[0].DirectVertexSpans -match '^[1-9]\d{0,10}$' -and
            $stats[0].DirectVertexMs -match '^\d{1,5}(\.\d+)?([Ee][+-]?\d{1,2})?$' -and
            $stats[0].RasterMs -match '^\d{1,5}(\.\d+)?([Ee][+-]?\d{1,2})?$' -and
            [double]$stats[0].DirectVertexMs -le [double]$stats[0].RasterMs+0.0001) { $zone=$stats[0] }
    }
    $samples=$v.bypass26_zero+$v.bypass26_nonzero
    $gate=$profiled -and $consistent -and $v.bypass26_predicated -gt 0 -and $samples -gt 0 -and
        !$v.bypass26_invalid -and !$v.width25_invalid -and $v.bypass26_zero -eq $v.width25_zero -and
        $samples -eq $v.width25_sampled
    $bank=$totals.Count -eq 1 -and $totals[0].local26_enabled_total -match '^[1-9]\d*$' -and
        $r.Count -eq 1 -and $r[0].VerifiedLocalPipeline -eq 'True' -and
        $r[0].Coverage -ceq $window.Coverage -and $r[0].CoveredSeconds -ceq [string]$window.Seconds
    $bound=$gate -and $bank -and !$v.render25_invalid -and
        $r[0].SampledLocalIndexCommands -match '^\d+$' -and [long]$r[0].SampledLocalIndexCommands -eq $v.render25_bound -and
        $v.local26_deep -le $v.local26_extended -and $v.local26_extended -le $v.render25_bound -and
        $v.render25_bound -le $v.bypass26_nonzero
    $status=if (!$consistent -or !$vertexOK) { 'Counter conflict' } elseif (!$enabled) { 'Control' }
        elseif (!$direct) { 'Direct off, shared geometry on' }
        elseif (!$profiled) { 'Clean drive, no GPU readback' }
        elseif (!$gate) { 'Incomplete or conflicting count samples' }
        elseif (!$bound) { 'Count verified, check index evidence' } else { 'Verified samples' }
    if ($partial) { $status="Partial 170/180 s. $status" }
    Write-Host "Patrick Mesh    $id    $status"
    if ($enabled -and $null -ne $known) {
        Write-Host "  Nonempty mesh compute dispatches bypassed during command recording    $known"
        Write-Host "  Live vertex shader draws    $($v.render27_draws)    Archive replays    $($v.static24_replay)    Shared direct outputs    $($v.bypass26_direct)"
        if ($zone) {
            Write-Host "  Timed vertex draw spans    $($zone.DirectVertexSpans)    $($zone.DirectVertexMs) ms/frame included in raster"
        }
        Write-Host "  Vertex path offers    $($v.render27_offers)    Limited    $($v.render27_limit)    Bind failures    $($v.render27_bind_fail)"
        Write-Host "  Shared indirect outputs of unknown size    $($v.bypass26_indirect)    Excluded from the total"
    }
    if ($gate) { Write-Host "  Sampled empty mesh commands suppressed    $($v.bypass26_zero)/$samples    No vertex work credited" }
    if ($bound) { Write-Host "  Verified local index commands    $($v.render25_bound)    Beyond previous two rows    $($v.local26_extended)" }
    [pscustomobject][ordered]@{
        Segment=$id; Mode=$meta.CaptureMode; Status=$status; LocalEnabled=$enabled; DirectEnabled=$direct; Windows=$window.Used
        Coverage=$window.Coverage; CoveredSeconds=$window.Seconds; ExpectedWindows=18
        OrderedCommands=$v.static24_draws
        SessionVertexCandidates=$session.candidates; SessionVertexReady=$session.ready
        SessionVertexTranslateFailures=$session.translate_fail; SessionVertexInterfaceFailures=$session.interface_fail
        SessionVertexValidationFailures=$session.validation_fail; SessionVertexUnattributedCandidates=$unattributed
        DirectVertexMs=$zone.DirectVertexMs; DirectVertexSpans=$zone.DirectVertexSpans; VertexTimingFrames=$zone.Frames
        OrderedDirectDraws=$recorded.render31_emitted; ImmediateDirectDraws=$recorded.render31_immediate
        OrderedStateReuses=$recorded.render31_state_reuse; RejectedForBatch=$recorded.render31_unsafe
        DirectBudgetSpent=$recorded.render31_units
        DirectVertexOffers=$v.render27_offers; DirectVertexLimit=$v.render27_limit
        DirectVertexBindFailures=$v.render27_bind_fail; DirectVertexCorners=$v.render27_corners
        DirectVertexDispatchesBypassed=$(if ($vertexOK) { $v.render27_draws })
        ArchivedFullMeshDispatches=$(if ($consistent) { $v.static24_replay })
        SameBatchDirectDispatchesBypassed=$(if ($consistent) { $v.bypass26_direct })
        SameBatchDirectGroupsBypassed=$(if ($consistent) { $v.bypass26_groups })
        SameBatchIndirectCommandsBypassed=$(if ($consistent) { $v.bypass26_indirect })
        KnownNonemptyDispatchesBypassed=$known
        Interpretation='Recorded commands only. Live vertex draws skip mesh compute and retain shader math. OrderedCommands excludes those draws. GPU completion and time savings are unconfirmed.'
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
elseif ($session.Count) {
    # Never invent a zero manual count for a failed, missing or malformed
    # capture. Pipeline creation happens at session scope before the route.
    [pscustomobject][ordered]@{
        Segment='Session'; Mode=$meta.CaptureMode; Status='No valid manual windows'
        LocalEnabled=$enabled; DirectEnabled=$direct; Windows=0; Coverage='Session only'; CoveredSeconds=0; ExpectedWindows=18
        SessionVertexCandidates=$session.candidates; SessionVertexReady=$session.ready
        SessionVertexTranslateFailures=$session.translate_fail; SessionVertexInterfaceFailures=$session.interface_fail
        SessionVertexValidationFailures=$session.validation_fail; SessionVertexUnattributedCandidates=$unattributed
        KnownNonemptyDispatchesBypassed=$null; DirectVertexDispatchesBypassed=$null
        ArchivedFullMeshDispatches=$null; SameBatchDirectDispatchesBypassed=$null
        Interpretation='Session pipeline counters only. No drive bypass count available.'
    } | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
}
if (!$profiled) { return }
$source=Join-Path $Output 'patrick-geometry26.txt'
if (![IO.File]::Exists($source) -or [IO.FileInfo]::new($source).Length -gt 12MB) { return }
$all=@()
foreach ($row in $results) {
    if ($row.Coverage -ne 'Complete') { continue }
    $segment=$row.Segment
    $clock=Get-Content -LiteralPath "$Output\$segment\capture-clock.txt" -Raw | ConvertFrom-StringData
    if ($clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or $clock.Scene -cne $segment.Split('-')[0]) { continue }
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$culture)
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$culture)
    if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    if (!('Patrick.Test31.Fields' -as [type])) { Add-Type -Path "$PSScriptRoot\Fields.cs" -ErrorAction Stop }
    $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
    try {
        [Patrick.Test31.Fields]::Run($source,$tmp,$segment,$start.ToUnixTimeMilliseconds())
        if ([IO.File]::Exists($tmp)) { $all+=@(Import-Csv -LiteralPath $tmp) }
    } finally { [IO.File]::Delete($tmp) }
}
if ($all) { $all | Export-Csv -LiteralPath $fields -NoTypeInformation -Encoding UTF8 }
