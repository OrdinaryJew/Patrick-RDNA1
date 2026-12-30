# CPU command recording and the retired GPU argument sample have separate
# clocks. Never project sampled single groups onto the whole drive.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test32-batches.csv'
if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
$profilePath=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '32' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly

$keys=@('indirect32_candidates','indirect32_unsafe','indirect32_observe','indirect32_resolve_failed',
    'indirect32_prepared','indirect32_fallback','indirect32_recorded','indirect32_sampled',
    'indirect32_bypass','indirect32_empty','indirect32_multi','indirect32_invalid','indirect32_conflict')
function Read-PatrickBatchSummary32([string]$File) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le 1MB) {
        Import-Csv -LiteralPath $File
    }
}
function Get-PatrickBatchResult32($Counts,$Scope,$Id,$Coverage,$Seconds,$Pipelines) {
    $v=$Counts
    # Counters are read individually. A partial submission can straddle an
    # interval. Preserve raw counts and expose differences, never repair them.
    $resolveDelta=$v.indirect32_candidates-($v.indirect32_unsafe+$v.indirect32_observe+
        $v.indirect32_resolve_failed+$v.indirect32_prepared)
    $recordDelta=$v.indirect32_prepared-($v.indirect32_fallback+$v.indirect32_recorded)
    $sampleDelta=$v.indirect32_sampled-($v.indirect32_bypass+$v.indirect32_empty+
        $v.indirect32_multi+$v.indirect32_invalid+$v.indirect32_conflict)
    $status=if ($v.indirect32_conflict) { 'Conflicting GPU arguments' }
        elseif ($sampleDelta) { 'Incomplete sample accounting' }
        elseif (!$v.indirect32_sampled) { 'No GPU samples' }
        elseif ($v.indirect32_bypass) { 'Single-group substitution observed' }
        else { 'No substitution observed in samples' }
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
    }
}
$totals=@(Read-PatrickBatchSummary32 "$Output\probe-totals.csv")
$session=@{}
if ($totals.Count -eq 1) {
    foreach ($k in @('indirect32_pipelines')+$keys) {
        $value=$totals[0].($k+'_total')
        if ($value -cmatch '^[0-9]{1,15}$') { $session[$k]=[long]$value }
    }
}
$drives=@(Read-PatrickBatchSummary32 "$Output\test32-capture.csv")
$results=@(
    if ($session.Count -eq ($keys.Count+1)) {
        Get-PatrickBatchResult32 $session 'Session' '' 'Cumulative' $null $session.indirect32_pipelines
    }
    if ($drives.Count -le 16) {
        foreach ($d in $drives) {
            $id=$d.Segment
            if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
                $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
                @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
            $window=Read-PatrickWindows28 $Output $id $keys
            if (!$window) { continue }
            Get-PatrickBatchResult32 $window.Counts 'Drive' $id $window.Coverage $window.Seconds $null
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
}
