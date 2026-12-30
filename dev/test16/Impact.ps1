# Run after capture. Never charge startup PSO creation to a manual segment.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$status="$Output\status.txt"
$last=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
$seen=$made=$reused=$null
$incremental=$false; $added=0
$readers=$fallback=$retained=$peakPending=$null
$standard=$pairs=$matched=$meshes=$pixels=$indexed=$limited=$written=$failed=$null
if (Test-Path "$Output\patrick-preload.txt") {
    foreach ($s in (Get-Content "$Output\patrick-preload.txt")) {
        if ($s -match '^Patrick pair22 completed=\d+ containers=\d+ added_variants=(\d{1,5}) base_scan=retained$') {
            $incremental=$true; $added=[int]$Matches[1]
        }
        if ($s -match '^Patrick render17 .*peak_pending_bytes=(\d+)') { $peakPending=$Matches[1] }
        if ($s -match '^Patrick render17 compact_readers=(\d+) fallback=(\d+) retained_bytes=(\d+)') {
            $readers=$Matches[1]; $fallback=$Matches[2]; $retained=$Matches[3]
        }
        if ($s -match '^Patrick assets16 pairs=(\d+) matched=(\d+) meshes=(\d+) pixels=(\d+) indexed_ready=(\d+) input_limit=(\d+) bytes_written=(\d+) report_failed=(true|false)') {
            $pairs=$Matches[1]; $matched=$Matches[2]; $meshes=$Matches[3]; $pixels=$Matches[4]
            $indexed=$Matches[5]; $limited=$Matches[6]; $written=$Matches[7]; $failed=$Matches[8]
        }
        if ($s -match '^Patrick assets16 pairs=.+ standard_ready=(\d+)') { $standard=$Matches[1] }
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
$compact=$stores=$null
$selection=foreach ($source in 'patrick-assets16.csv','native.assets.csv') {
    $path=Join-Path $Output $source
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
    $audit=@(Import-Csv -LiteralPath $path)
    if ($source -eq 'patrick-assets16.csv' -and $audit.Count -and $failed -eq 'false') {
        $ready=@($audit | Where-Object { $_.status -in 'created','reused' })
        $compact=@($ready | Where-Object kind -eq 'compact').Count
        $stores=@($ready | Where-Object kind -eq 'stores').Count
        # A retained base receipt covers the original scan. Incremental
        # refreshes append rows, including variants with no removable tail.
        $base=[long]$made+[long]$reused
        if (!$incremental) {
            if ($ready.Count -ne $base) { Add-Content $status 'Incomplete layout decision audit.' }
        } else {
            $extra=[long]$audit.Count-[long]$seen
            if ($extra -lt $added -or $ready.Count -lt $base -or ($ready.Count-$base) -gt $extra) {
                Add-Content $status 'Incomplete incremental layout decision audit.'
            }
        }
    }
    foreach ($g in ($audit | Group-Object kind,status,unpack,standard)) {
        $first=$g.Group[0]
        [pscustomobject]@{
            Source=$source; Kind=$first.kind; Status=$first.status; Indexed=$first.unpack; Standard=$first.standard
            Rows=$g.Count; DistinctPairs=@($g.Group | ForEach-Object { "$($_.mesh),$($_.pixel)" } | Sort-Object -Unique).Count
        }
    }
}
if ($selection) { $selection | Export-Csv "$Output\test16-decisions.csv" -NoTypeInformation }
if ($failed -eq 'true') { Add-Content $status 'Preload audit incomplete. Check the preload counters.' }
if ([long]$limited) { Add-Content $status 'Preload input retention limit reached. Some pairs could not be scheduled.' }
$session=[pscustomobject]@{
    Build=$meta.Native; Mode=$meta.CaptureMode; LayoutsEnabled=$meta.LayoutsEnabled
    LayoutsRequested=$meta.LayoutsRequested; LayoutsAvailable=$meta.LayoutsAvailable
    CacheFiles=$meta.LayoutFiles; CacheBytes=$meta.LayoutBytes
    RetainedBaseScan=$incremental; LatestRefreshVariants=$added
    KnownPairs=$pairs; MatchedPairs=$matched; MeshShaders=$meshes; PixelShaders=$pixels
    CompactVariants=$compact; PrunedVariants=$stores; IndexedVariants=$indexed; StandardVariants=$standard
    PreloadInputLimits=$limited; AssetBytesWritten=$written; PreloadReportFailed=$failed
    CandidateVariants=$seen; Generated=$made; Reused=$reused
    Requests=$last.asset16_requests_total; LayoutMatches=$last.asset16_hits_total
    Misses=$last.asset16_misses_total; LookupCpuUs=$last.asset16_lookup_us_total
    PipelineCandidates=$last.asset16_color_candidates_total; UnknownPairRequests=$last.asset16_unknown_pairs_total
    StandardHits=$last.asset16_standard_hits_total; StandardMisses=$last.asset16_standard_misses_total
    StandardLookupAndValidationUs=$last.asset16_standard_us_total; StandardReady=$last.asset16_standard_ready_total
    IndexedHits=$last.asset16_index_hits_total; IndexedReady=$last.asset16_index_ready_total
    CompactPipelines=$last.asset16_compact_pipelines_total; StorePipelines=$last.asset16_store_pipelines_total
    AcceptedPipelines=$last.asset16_accepted_total
    LayoutReductionPct=$(if ($null -ne $shrink) { [math]::Round(100-$shrink,3) })
    GroupedPrepReady=$last.mesh16_pipeline_ready_total; GroupedPrepFailed=$last.mesh16_pipeline_failed_total
    LightingReady=$last.resolve_shared_ready_total; LightingFallback=$last.resolve_shared_fallback_total
}
if ($meta.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
    $session | Add-Member NoteProperty CompactReaders $readers
    $session | Add-Member NoteProperty ReaderFallbacks $fallback
    $session | Add-Member NoteProperty InputBytesRetained $retained
    $session | Add-Member NoteProperty PeakPendingInputBytes $peakPending
    $session | Add-Member NoteProperty TriangleReuseRequested $meta.TopologyRequested
}
$session | Export-Csv "$Output\test16-assets.csv" -NoTypeInformation
if ($meta.LayoutsRequested -eq 'True' -and $meta.LayoutsAvailable -eq 'False') {
    Add-Content $status 'Layout cache absent. Running with the original shaders. Option 1 rebuilds the layouts.'
}
if ($meta.LayoutsEnabled -eq 'True' -and [long]$session.AcceptedPipelines -eq 0) {
    if ([long]$session.IndexedReady -or [long]$session.StandardReady) {
        Add-Content $status 'Only prebuilt unpack shaders were used. Option 8 can compare startup. No smaller mesh records were accepted.'
    } else { Add-Content $status 'No generated assets accepted. Skip the assets-off comparison.' }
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
    foreach ($field in 'asset16_compact_direct','asset16_compact_indirect','asset16_direct_groups',
        'asset16_direct_saved_bytes','asset16_store_direct','asset16_store_indirect',
        'mesh16_prep_records','mesh16_prep_dispatches','mesh16_prep_saved','mesh16_batches',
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
        CompactDirectRequests=$sums.asset16_compact_direct; CompactIndirectRequests=$sums.asset16_compact_indirect
        DirectGroupsRequested=$sums.asset16_direct_groups; EstimatedDirectBytesAvoided=$sums.asset16_direct_saved_bytes
        PrunedDirectRequests=$sums.asset16_store_direct; PrunedIndirectRequests=$sums.asset16_store_indirect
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
