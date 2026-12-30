# CPU command recording and the retired GPU argument sample have separate
# clocks. Never project sampled single groups onto the whole drive.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test34-batches.csv'
if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
$routes=Join-Path $Output 'test34-routes.csv'
if ([IO.File]::Exists($routes)) { [IO.File]::Delete($routes) }
$profilePath=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
$diagnostic=$meta.CaptureMode -eq 'Diagnostic' -and $meta.ProfileGpu -eq 'True'
$clean=$meta.CaptureMode -eq 'Clean' -and $meta.ProfileGpu -eq 'False'
if ($meta.Generation -ne '34' -or (!$diagnostic -and !$clean) -or
    $meta.DirectVertexRequested -notin 'True','False' -or
    $meta.IndirectTrialRequested -ne $meta.DirectVertexRequested) { return }
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly

$keys=@('indirect32_candidates','indirect32_unsafe','indirect32_observe','indirect32_resolve_failed',
    'indirect32_prepared','indirect32_fallback','indirect32_recorded','indirect32_sampled',
    'indirect32_bypass','indirect32_empty','indirect32_multi','indirect32_invalid','indirect32_conflict',
    'indirect33_mixed_batches','indirect33_mixed_records','indirect33_mixed_trials',
    'indirect33_sparse_batches','indirect33_sparse_trials','indirect33_reject_layout',
    'indirect33_reject_source','indirect33_reject_shared','indirect33_reject_program',
    'indirect33_reject_plan','indirect33_snapshot_hits','indirect33_snapshot_misses',
    'indirect33_recovered_sampled','indirect33_recovered_bypass','indirect33_recovered_conflict',
    'indirect33_recovered_multi','render27_draws','render31_immediate',
    'render34_direct_considered','render34_direct_unbatched','render34_direct_defer_failed',
    'render34_direct_ordered','render34_direct_limited','render34_direct_control',
    'render34_trial_considered','render34_trial_deferred','render34_trial_selected','render34_trial_control',
    'render34_corner_deltas','render34_corner_constants_saved','render34_corner_views_saved',
    'render34_corner_static_saved','render34_route_rows','render34_route_dropped')
function Read-PatrickBatchSummary33([string]$File) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le 1MB) {
        Import-Csv -LiteralPath $File
    }
}
function Get-PatrickBatchResult33($Counts,$Scope,$Id,$Coverage,$Seconds,$Pipelines) {
    $v=$Counts
    # Counters are read individually. A partial submission can straddle an
    # interval. Preserve raw counts and expose differences, never repair them.
    $resolveDelta=$v.indirect32_candidates-($v.indirect32_unsafe+$v.indirect32_observe+
        $v.indirect32_resolve_failed+$v.indirect32_prepared)
    $recordDelta=$v.indirect32_prepared-($v.indirect32_fallback+$v.indirect32_recorded)
    $sampleDelta=$v.indirect32_sampled-($v.indirect32_bypass+$v.indirect32_empty+
        $v.indirect32_multi+$v.indirect32_invalid+$v.indirect32_conflict)
    $recovered=$v.indirect33_mixed_trials+$v.indirect33_sparse_trials
    $fallbackDelta=$v.indirect32_fallback-($v.indirect33_reject_layout+$v.indirect33_reject_source+
        $v.indirect33_reject_shared+$v.indirect33_reject_program+$v.indirect33_reject_plan)
    $snapshotDelta=($v.indirect32_prepared+$v.indirect32_resolve_failed)-
        ($v.indirect33_snapshot_hits+$v.indirect33_snapshot_misses)
    $unselected=$v.indirect33_recovered_sampled-($v.indirect33_recovered_bypass+
        $v.indirect33_recovered_conflict+$v.indirect33_recovered_multi)
    $badSubset=($unselected -lt 0 -or $unselected -gt ($v.indirect32_empty+$v.indirect32_invalid) -or
        $v.indirect33_recovered_sampled -gt $v.indirect32_sampled -or
        $v.indirect33_recovered_bypass -gt $v.indirect32_bypass -or
        $v.indirect33_recovered_multi -gt $v.indirect32_multi)
    $status=if ($v.indirect32_conflict -or $v.indirect33_recovered_conflict) { 'Conflicting GPU arguments' }
        elseif ($sampleDelta) { 'Incomplete sample accounting' }
        elseif ($badSubset) { 'Inconsistent recovered sample counts' }
        elseif (!$v.indirect32_sampled) { 'No GPU samples' }
        elseif ($v.indirect32_bypass) { 'Single-group substitution observed' }
        else { 'No substitution observed in samples' }
    $recordOK=(!$resolveDelta -and !$recordDelta -and !$fallbackDelta -and !$snapshotDelta -and
        $recovered -le $v.indirect32_recorded -and $v.indirect33_mixed_trials -le $v.indirect33_mixed_records)
    $samplesOK=(!$badSubset -and !$sampleDelta -and !$v.indirect32_conflict -and !$v.indirect33_recovered_conflict)
    $directDelta=$v.render34_direct_considered-($v.render34_direct_control+$v.render34_direct_unbatched+
        $v.render34_direct_defer_failed+$v.render34_direct_ordered+$v.render34_direct_limited)
    $trialDelta=$v.render34_trial_considered-($v.render34_trial_deferred+$v.render34_trial_selected+
        $v.render34_trial_control)
    $directOK=(!$directDelta -and !$v.render31_immediate -and
        $v.render34_corner_deltas*3 -eq $v.render34_corner_static_saved)
    $trialOK=(!$trialDelta -and $v.render34_trial_selected -eq $v.indirect32_candidates)
    $off=($clean -and $meta.DirectVertexRequested -eq 'False')
    $offVerified=$off -and $directOK -and $trialOK -and $recordOK -and
        $Coverage -ne 'Partial' -and !$v.render27_draws -and !$v.indirect32_recorded -and
        !$v.render34_direct_considered -and !$v.render34_trial_considered -and !$v.render34_corner_deltas
    [pscustomobject][ordered]@{
        Scope=$Scope; Segment=$Id; Coverage=$Coverage; Seconds=$Seconds
        RoutesRequested=$meta.DirectVertexRequested; DirectOffVerified=$(if ($off) { $offVerified })
        DirectConsidered=$v.render34_direct_considered; DirectControl=$v.render34_direct_control
        DirectUnbatched=$v.render34_direct_unbatched; DirectDeferFailed=$v.render34_direct_defer_failed
        DirectLimited=$v.render34_direct_limited; DirectAccepted=$v.render34_direct_ordered
        DirectRecorded=$v.render27_draws; ImmediateDraws=$v.render31_immediate
        DirectPolicyBalanced=$directOK; TrialPolicyBalanced=$trialOK
        TrialConsidered=$v.render34_trial_considered; TrialControl=$v.render34_trial_control
        TrialDeferred=$v.render34_trial_deferred; TrialSelected=$v.render34_trial_selected
        ConsecutiveRootReuses=$v.render34_corner_deltas
        ConstantWordsSaved=$v.render34_corner_constants_saved; ViewSetsSaved=$v.render34_corner_views_saved
        StaticSetsSaved=$v.render34_corner_static_saved
        RouteRowsWritten=$v.render34_route_rows; RouteRowsDropped=$v.render34_route_dropped
        SessionPipelines=$Pipelines; ResolveCandidates=$v.indirect32_candidates
        UnsafeBindings=$v.indirect32_unsafe; PreservedForDiscovery=$v.indirect32_observe
        ResolutionFailed=$v.indirect32_resolve_failed; BothPathsPrepared=$v.indirect32_prepared
        OriginalPathOnly=$v.indirect32_fallback; ConditionalCommandsRecorded=$v.indirect32_recorded
        ResolveResidual=$resolveDelta; RecordResidual=$recordDelta
        RetiredArgumentSamples=$v.indirect32_sampled; SingleGroupSamples=$v.indirect32_bypass
        EmptySamples=$v.indirect32_empty; MultiGroupSamples=$v.indirect32_multi
        OversizeSamples=$v.indirect32_invalid; ConflictingSamples=$v.indirect32_conflict
        SampleResidual=$sampleDelta; WitnessStatus=$status
        # Mixed takes priority. Sparse counts only all-ordered batches that
        # previously failed the dispatch-savings gate. The sets are disjoint.
        MixedBatches=$v.indirect33_mixed_batches; MixedGroupedRecords=$v.indirect33_mixed_records
        MixedTrials=$v.indirect33_mixed_trials; SparseOnlyBatches=$v.indirect33_sparse_batches
        SparseOnlyTrials=$v.indirect33_sparse_trials; RecoveredTrials=$recovered
        RejectLayout=$v.indirect33_reject_layout; RejectSource=$v.indirect33_reject_source
        RejectShared=$v.indirect33_reject_shared; RejectProgram=$v.indirect33_reject_program
        RejectPlan=$v.indirect33_reject_plan; FallbackResidual=$fallbackDelta
        SnapshotHits=$v.indirect33_snapshot_hits; SnapshotMisses=$v.indirect33_snapshot_misses
        SnapshotResidual=$snapshotDelta; CommandCountsBalanced=$recordOK
        OriginalPathPct=$(if ($recordOK -and $v.indirect32_prepared) {
            [Math]::Round(100.0*$v.indirect32_fallback/$v.indirect32_prepared,3) })
        RecoveredArgumentSamples=$v.indirect33_recovered_sampled
        RecoveredSingleGroupSamples=$v.indirect33_recovered_bypass
        RecoveredMultiGroupSamples=$v.indirect33_recovered_multi
        RecoveredConflictingSamples=$v.indirect33_recovered_conflict
        RecoveredEmptyOrOversize=$(if ($samplesOK) { $unselected })
        SampleCountsBalanced=$samplesOK
        RecoveredSingleGroupSamplePct=$(if ($samplesOK -and $v.indirect33_recovered_sampled) {
            [Math]::Round(100.0*$v.indirect33_recovered_bypass/$v.indirect33_recovered_sampled,3) })
    }
}
$totals=@(Read-PatrickBatchSummary33 "$Output\probe-totals.csv")
$session=@{}
if ($totals.Count -eq 1) {
    foreach ($k in @('indirect32_pipelines')+$keys) {
        $value=$totals[0].($k+'_total')
        if ($value -cmatch '^[0-9]{1,15}$') { $session[$k]=[long]$value }
    }
}
$drives=@(Read-PatrickBatchSummary33 "$Output\test34-capture.csv")
$results=@(
    if ($session.Count -eq ($keys.Count+1)) {
        Get-PatrickBatchResult33 $session 'Session' '' 'Cumulative' $null $session.indirect32_pipelines
    }
    if ($drives.Count -le 16) {
        foreach ($d in $drives) {
            $id=$d.Segment
            if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne $meta.CaptureMode -or
                $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
                @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
            $window=Read-PatrickWindows28 $Output $id $keys
            if (!$window) { continue }
            Get-PatrickBatchResult33 $window.Counts 'Drive' $id $window.Coverage $window.Seconds $null
        }
    }
)
if (!$results.Count) { return }
$results | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
foreach ($r in $results) {
    $name=if ($r.Scope -eq 'Session') { 'Session' } else { "$($r.Segment) $($r.Seconds)s" }
    Write-Host "Patrick Render    $name    Ordered draws $($r.DirectRecorded)    Conditional commands $($r.ConditionalCommandsRecorded)    Kept on original path by policy $($r.TrialDeferred)"
    if ($r.RoutesRequested -eq 'False' -and !$r.DirectOffVerified) { Write-Warning 'Direct-off baseline could not be verified.' }
    if (!$r.DirectPolicyBalanced -or !$r.TrialPolicyBalanced -or !$r.CommandCountsBalanced) {
        Write-Warning 'Route counters did not balance over this interval.'
    }
    if ($diagnostic) {
        Write-Host "  GPU samples $($r.RetiredArgumentSamples)    Single groups $($r.SingleGroupSamples)    Conflicts $($r.ConflictingSamples)"
        if (!$r.SampleCountsBalanced) { Write-Warning 'GPU sample counts disagree. Review the batch report before comparing routes.' }
    }
}

# Classify submissions on the clock carried by the recorded command. The
# separate diagnostic counters record retirement, which may occur later.
# Ordinary samples from a shortlisted shader can include discovery holds,
# control frames or ineligible pipeline variants. Never label them bypasses.
if (!$diagnostic) { return }
$raw=Join-Path $Output 'patrick-route34.txt'
if (![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 8MB) { return }
$lines=[IO.File]::ReadAllLines($raw)
if ($lines.Length -lt 2 -or $lines.Length -gt 65537 -or
    $lines[0] -cne 'UtcMs,Epoch,Mesh,Pixel,Trial,Class') { return }
$shortlist='45f081396c2c59ba','82585ef9bcdc4f9f'
$tracked=$shortlist+@('0a2ea81ca59d6510','b7a81f5b96f4ca93','8f690b0f5dbbce02',
    '9bfc2a16c35cb95b','cf43bdbfc75c9296','c5ffa556ab926155','ba8d52f4ea1a1bac')
$ranges=@(foreach ($r in $results) {
    if ($r.Scope -ne 'Drive' -or $r.Coverage -ne 'Complete') { continue }
    $clockPath=Join-Path $Output "$($r.Segment)\capture-clock.txt"
    if (![IO.File]::Exists($clockPath) -or [IO.FileInfo]::new($clockPath).Length -gt 64KB) { continue }
    try {
        $clock=Get-Content -LiteralPath $clockPath -Raw | ConvertFrom-StringData
        if ($clock.Marked -ne 'True' -or $clock.Scene -cne $r.Segment.Split('-')[0] -or
            $clock.RequestedSeconds -ne '180') { continue }
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
    } catch { continue }
    if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    [pscustomobject]@{Id=$r.Segment; Start=$start.ToUnixTimeMilliseconds(); End=$end.ToUnixTimeMilliseconds()}
})
if (!$ranges.Count) { return }
$groups=@{}
for ($i=1;$i -lt $lines.Length;$i++) {
    if ($lines[$i] -cnotmatch '^\d{13},\d{1,20},[0-9a-f]{16},[0-9a-f]{16},[01],(Single|Multi|Empty|Oversize|Conflict)$') { return }
    $f=$lines[$i].Split(',')
    $stamp=[long]$f[0]
    if ($f[2] -cnotin $tracked -or ($f[4] -eq '1' -and $f[2] -cnotin $shortlist)) { return }
    $selected=$null
    foreach ($range in $ranges) {
        if ($stamp -lt $range.Start -or $stamp -ge $range.End) { continue }
        if ($selected) { return }
        $selected=$range.Id
    }
    if (!$selected) { continue }
    $key=$selected+'|'+$f[2]+'|'+$f[3]+'|'+$f[4]
    if (!$groups.ContainsKey($key)) {
        if ($groups.Count -ge 4096) { return }
        $groups[$key]=@{Segment=$selected;Mesh=$f[2];Pixel=$f[3];Trial=($f[4] -eq '1')
            Single=0;Multi=0;Empty=0;Oversize=0;Conflict=0;Epochs=@{}}
    }
    $g=$groups[$key]
    $g[$f[5]]++
    $g.Epochs[$f[1]]=$true
}
$classified=@(foreach ($k in ($groups.Keys | Sort-Object)) {
    $g=$groups[$k]
    $total=$g.Single+$g.Multi+$g.Empty+$g.Oversize+$g.Conflict
    [pscustomobject][ordered]@{
        Segment=$g.Segment; Mesh=$g.Mesh; Pixel=$g.Pixel; Shortlisted=($g.Mesh -cin $shortlist)
        Path=$(if ($g.Trial) { 'Conditional' } else { 'Original' })
        Epochs=$g.Epochs.Count; Samples=$total; Single=$g.Single; Multi=$g.Multi; Empty=$g.Empty
        Oversize=$g.Oversize; Conflicts=$g.Conflict
        VerifiedSubstitutions=$(if ($g.Trial) { $g.Single } else { 0 })
        SingleSamplePct=$(if (!$g.Conflict) { [math]::Round(100.0*$g.Single/$total,3) })
        Scope='Retired GPU samples by recording time. Original single-group records do not establish eligibility or savings.'
    }
})
if ($classified.Count) { $classified | Export-Csv -LiteralPath $routes -NoTypeInformation -Encoding UTF8 }
