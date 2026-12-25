# Run after capture. Never charge startup PSO creation to a manual segment.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$status="$Output\status.txt"
$last=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
$seen=$made=$reused=$null
if (Test-Path "$Output\patrick-preload.txt") {
    foreach ($s in (Get-Content "$Output\patrick-preload.txt")) {
        if ($s -match '^Patrick assets16 candidates=(\d+) created=(\d+) reused=(\d+)') {
            $seen=$Matches[1]; $made=$Matches[2]; $reused=$Matches[3]
        }
    }
}
function Get-PatrickPercent16($Amount,$Base) {
    if ($Amount -match '^\d+$' -and $Base -match '^[1-9]\d*$' -and [double]$Amount -le [double]$Base) {
        [math]::Round(100.0*[double]$Amount/[double]$Base,3)
    }
}
$shrink=Get-PatrickPercent16 $last.asset16_packed_bytes_total $last.asset16_original_bytes_total
$session=[pscustomobject]@{
    Build=$meta.Native; Mode=$meta.CaptureMode; LayoutsEnabled=$meta.LayoutsEnabled
    LayoutsRequested=$meta.LayoutsRequested; LayoutsAvailable=$meta.LayoutsAvailable
    CacheFiles=$meta.LayoutFiles; CacheBytes=$meta.LayoutBytes
    CandidateVariants=$seen; Generated=$made; Reused=$reused
    Requests=$last.asset16_requests_total; LayoutMatches=$last.asset16_hits_total
    Misses=$last.asset16_misses_total; LookupCpuUs=$last.asset16_lookup_us_total
    AcceptedPipelines=$last.asset16_accepted_total
    LayoutReductionPct=$(if ($null -ne $shrink) { [math]::Round(100-$shrink,3) })
    GroupedPrepReady=$last.mesh16_pipeline_ready_total; GroupedPrepFailed=$last.mesh16_pipeline_failed_total
    LightingReady=$last.resolve_shared_ready_total; LightingFallback=$last.resolve_shared_fallback_total
}
$session | Export-Csv "$Output\test16-assets.csv" -NoTypeInformation
if ($meta.LayoutsRequested -eq 'True' -and $meta.LayoutsAvailable -eq 'False') {
    Add-Content $status 'Layout cache absent. Running with the original shaders. Option 1 rebuilds the layouts.'
}
if ($meta.LayoutsEnabled -eq 'True' -and [long]$session.AcceptedPipelines -eq 0) {
    Add-Content $status 'No generated color layout accepted. Keep the original shader fallback. Skip the layouts-off comparison.'
}
if ([long]$session.GroupedPrepFailed) { Add-Content $status 'Grouped mesh preparation unavailable. Check native PSO creation.' }
if ([long]$session.LightingFallback) { Add-Content $status 'Shared probe resolve unavailable. Confirm previous lighting path.' }
$segments=foreach ($folder in Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*') {
    $windows=Join-Path $folder.FullName 'bottleneck-windows.csv'
    if (!(Test-Path -LiteralPath $windows)) { continue }
    $all=@(Import-Csv -LiteralPath $windows)
    $valid=@($all | Where-Object { $_.Complete -eq 'True' -and [long]$_.native_present_ok_delta -gt 0 })
    if (!$valid.Count) { continue }
    $sums=@{}
    foreach ($field in 'mesh16_prep_records','mesh16_prep_dispatches','mesh16_prep_saved','mesh16_batches',
        'mesh16_fallback_batches','mesh16_fences_saved','mesh_pair128_indirect_draws','mem16_early_fallback',
        'mem16_growth_bytes','hybrid_growth_denied','hybrid_placed','hybrid_bytes','missing_mesh_pso') {
        $key=$field+'_delta'
        $known=@($valid | Where-Object { $_.$key -match '^\d+$' })
        if ($known.Count -eq $valid.Count) { $sums[$field]=[long]($known | Measure-Object $key -Sum).Sum }
    }
    $consistent=if ($null -ne $sums.mesh16_prep_saved -and $null -ne $sums.mesh16_prep_dispatches -and
        $null -ne $sums.mesh16_prep_records) { $sums.mesh16_prep_records -eq $sums.mesh16_prep_dispatches+$sums.mesh16_prep_saved }
    $attempts=if ($null -ne $sums.mem16_early_fallback -and $null -ne $sums.hybrid_growth_denied) {
        $sums.mem16_early_fallback+$sums.hybrid_growth_denied
    }
    [pscustomobject]@{
        Segment=$folder.Name; Mode=$meta.CaptureMode; LayoutsEnabled=$meta.LayoutsEnabled
        Windows=$valid.Count; AvailableWindows=$all.Count; MeshMisses=$sums.missing_mesh_pso
        Batches=$sums.mesh16_batches; FallbackBatches=$sums.mesh16_fallback_batches
        Records=$sums.mesh16_prep_records; Dispatches=$sums.mesh16_prep_dispatches
        DispatchesSaved=$sums.mesh16_prep_saved; CounterAgreement=$consistent
        DispatchReductionPct=$(if ($consistent) { Get-PatrickPercent16 $sums.mesh16_prep_saved $sums.mesh16_prep_records })
        EligibleIndirectDraws=$sums.mesh_pair128_indirect_draws; BarrierCallsAvoided=$sums.mesh16_fences_saved
        EarlyFallbacks=$sums.mem16_early_fallback; GrowthDenied=$sums.hybrid_growth_denied
        CombinedGrowthRefusals=$attempts; RequestedGrowthBytes=$sums.mem16_growth_bytes
        SharedPlacements=$sums.hybrid_placed; SharedAdmittedBytes=$sums.hybrid_bytes
    }
}
if ($segments) { $segments | Export-Csv "$Output\test16-impact.csv" -NoTypeInformation }
