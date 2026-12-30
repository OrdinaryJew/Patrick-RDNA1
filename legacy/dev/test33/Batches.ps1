# CPU command recording and the retired GPU argument sample have separate
# clocks. Never project sampled single groups onto the whole drive.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test33-batches.csv'
if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
$profilePath=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '33' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly

$keys=@('indirect32_candidates','indirect32_unsafe','indirect32_observe','indirect32_resolve_failed',
    'indirect32_prepared','indirect32_fallback','indirect32_recorded','indirect32_sampled',
    'indirect32_bypass','indirect32_empty','indirect32_multi','indirect32_invalid','indirect32_conflict',
    'indirect33_mixed_batches','indirect33_mixed_records','indirect33_mixed_trials',
    'indirect33_sparse_batches','indirect33_sparse_trials','indirect33_reject_layout',
    'indirect33_reject_source','indirect33_reject_shared','indirect33_reject_program',
    'indirect33_reject_plan','indirect33_snapshot_hits','indirect33_snapshot_misses',
    'indirect33_recovered_sampled','indirect33_recovered_bypass','indirect33_recovered_conflict',
    'indirect33_recovered_multi')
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
    [pscustomobject][ordered]@{
        Scope=$Scope; Segment=$Id; Coverage=$Coverage; Seconds=$Seconds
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
$drives=@(Read-PatrickBatchSummary33 "$Output\test33-capture.csv")
$results=@(
    if ($session.Count -eq ($keys.Count+1)) {
        Get-PatrickBatchResult33 $session 'Session' '' 'Cumulative' $null $session.indirect32_pipelines
    }
    if ($drives.Count -le 16) {
        foreach ($d in $drives) {
            $id=$d.Segment
            if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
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
    Write-Host "Patrick Render    $name    GPU-selected indirect draws"
    Write-Host "  Conditional commands recorded $($r.ConditionalCommandsRecorded)    $($r.WitnessStatus)"
    Write-Host "  Retired argument samples $($r.RetiredArgumentSamples)    Single-group mesh bypass samples $($r.SingleGroupSamples)    Conflicts $($r.ConflictingSamples)"
    Write-Host "  Newly eligible commands    Mixed $($r.MixedTrials)    Sparse only $($r.SparseOnlyTrials)    Still on original path $($r.OriginalPathOnly)"
    if (!$r.CommandCountsBalanced) { Write-Warning 'Command counters did not balance across this interval.' }
    if ($r.SampleCountsBalanced) {
        Write-Host "  Newly eligible samples    $($r.RecoveredSingleGroupSamples) single-group substitutions in $($r.RecoveredArgumentSamples) retired samples"
    } else { Write-Warning 'GPU sample counts disagree. Review the batch report before comparing routes.' }
}
