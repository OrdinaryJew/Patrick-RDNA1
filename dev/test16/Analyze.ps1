[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$status=Join-Path $Output 'status.txt'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { throw 'Expected Test 16 through 62 metadata.' }
$generation=[int]$meta.Generation
# PresentMon remains useful even after an interrupted native log.
& "$PSScriptRoot\PeakFrames.ps1" -Output $Output
& "$PSScriptRoot\Survey.ps1" -Output $Output
& "$PSScriptRoot\PairCosts.ps1" -Output $Output
if ($generation -eq 16) { & "$PSScriptRoot\Route.ps1" -Output $Output }
& "$PSScriptRoot\Memory.ps1" -Output $Output
# Cross-check the raw counter reconstruction against the scene report.
# Incomplete intervals never qualify even if every observed value was fast.
if (Test-Path "$Output\test$generation-summary.csv") {
    $raw=@(if (Test-Path "$Output\test16-peaks.csv") { Import-Csv "$Output\test16-peaks.csv" })
    $results=@(Import-Csv "$Output\test$generation-summary.csv")
    foreach ($s in $results) {
        $row=@($raw | Where-Object Segment -eq $s.Segment)
        if ($row.Count -ne 1 -or $row[0].Complete -ne 'True' -or
            $row[0].Below80ms -ne $s.PeakBelow80ms -or $row[0].Below100ms -ne $s.PeakBelow100ms -or
            $row[0].AtLeast80ms -ne $s.AtLeast80ms -or $row[0].AtLeast100ms -ne $s.AtLeast100ms -or
            [math]::Abs([double]$row[0].PeakMs - [double]$s.PeakFrameMs) -gt 0.00001) {
            $s.PeakBelow80ms=$null
            $s.PeakBelow100ms=$null
            $s.Status='Review peak coverage'
        }
    }
    if ($results.Count) { $results | Export-Csv "$Output\test$generation-summary.csv" -NoTypeInformation }
}
$fields=@(
    'mesh_pair128_direct_draws','mesh_pair128_indirect_draws','mesh_pair128_narrow_draws',
    'mesh_pair128_fallback_draws','gather_output_missing','gather_flags_missing',
    'gather_flags_mismatch','gather_mask_missing','gather_list_missing',
    'gather_grid_mismatch','gather_extent_mismatch','single_dispatch_clamps',
    'multi_dispatch_clamps','pass19_groups','pass91_groups',
    'pass19_indirect_calls','pass91_indirect_calls',
    'prep_lists_us','prep_copy_us',
    'prep_upload_us','prep_objects_us','prep_card_us',
    'prep_close_us','prep_settle_us','prep_submissions',
    'prep_list_count','flags_undeclared','flags_unbound','flags_view_rejected',
    'mip_send_us','texture_drain_us','texture_flip_us','mip_burst_us','mip_ops','compute_words_saved','raster_words_saved',
    'mesh_direct_keys','mesh_prior_frame_keys','mesh_same_frame_keys','mesh_key_conflicts',
    'mesh_direct_key_bytes','mesh_prior_key_bytes','mesh_indirect_unresolved','mip_targets',
    'mip_uploads','mip_gpu_uploads','mip_copy_regions','mip_footprint_bytes',
    'mip_gpu_footprint_bytes','mip_waves','mip_barriers','compute_thread_dispatches',
    'compute_requested_threads','compute_padded_threads','compute_unknown_shape','compute_clamped',
    'pso_shared_hits','pso_shared_inserts','pso_trimmed','ram_shader_hits',
    'ram_shader_misses','ram_shader_admit_bytes','ram_shader_release_bytes','ram_shader_hit_bytes',
    'ram_pressure_samples','ram_budget_samples','ram_budget_mib','ram_shader_live_bytes',
    'ram_shader_read_us','ram_shader_hit_us','mip_repeat_targets',
    'mesh_arg_prior','mesh_arg_same','mesh_arg_conflicts','copy_queue_bytes',
    'copy_queue_regions','copy_queue_lists','copy_tile_dependencies','readback_declared_bytes',
    'helper_texture_barriers','helper_buffer_barriers','mesh_survey_ns',
    'hybrid_samples','hybrid_tight','hybrid_enabled','hybrid_free_mib',
    'hybrid_commit_mib','hybrid_ws_mib','hybrid_live_bytes','hybrid_reserved_bytes',
    'hybrid_small_heaps','hybrid_growth_denied','hybrid_heap_failed','hybrid_placement_failed',
    'hybrid_hold_failed','hybrid_bad_class','hybrid_budget_denied','hybrid_pressure_denied',
    'hybrid_ram_denied','hybrid_placed','hybrid_bytes','hybrid_large_bytes',
    'hybrid_large_candidates','hybrid_large_candidate_bytes','peer_reuse_count','peer_new_count',
    'peer_reuse_bytes','peer_pool_trim_bytes','peer_hybrid_ticks','flags_placed_buffer',
    'flags_placed_texture','flags_srv_buffer','flags_srv_mip','flags_srv_array',
    'flags_srv_other','flags_wrong_type','flags_copy_absent','flags_extent_invalid'
)
$fields += @(& "$PSScriptRoot\Counters.ps1" -Generation $generation)
& "$PSScriptRoot\..\test12\Analyze.ps1" -Output $Output -ExtraCounters $fields
if (!(Test-Path "$Output\probe-totals.csv")) { return }
$last=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
$missing=@(foreach ($key in ($fields + @('render_tile_ready','render_tile_fallback'))) {
    if ($last.($key+'_total') -notmatch '^\d+$') { $key }
})
if ($missing.Count) {
    Add-Content $status "Incomplete Test $generation counters. Missing $($missing -join ', ')"
    return
}
& "$PSScriptRoot\Impact.ps1" -Output $Output
if ([long]$last.render_tile_fallback_total -gt 0) { Add-Content $status 'Lighting tile failed to compile. Previous resolve requested.' }
elseif (![long]$last.render_tile_ready_total) { Add-Content $status 'No lighting tile initialization recorded.' }
if (!(Test-Path "$Output\test$generation-budget.csv")) { return }
$rows=foreach ($segment in (Import-Csv "$Output\test$generation-budget.csv")) {
    $r=[ordered]@{Segment=$segment.Segment; Mode=$meta.CaptureMode; Scene=$meta.Scene
        Complete=$segment.Complete; NativeWindows=$segment.NativeWindows
        TilePipelineCreated=$last.render_tile_ready_total; TilePipelineFallback=$last.render_tile_fallback_total
        QuadDrawsPerFrame=$null; QuadPct=$null; QuadNarrowPct=$null; SingleClampPct=$null; GatherFailure=$null; LargestPrepBucket=$null}
    $paired=$segment.mesh_pair128_direct_draws_per_present
    $indirect=$segment.mesh_pair128_indirect_draws_per_present
    $fallback=$segment.mesh_pair128_fallback_draws_per_present
    if ($paired -ne '' -and $indirect -ne '' -and $fallback -ne '') {
        $used=[double]$paired+[double]$indirect
        $r.QuadDrawsPerFrame=$used
        $eligible=$used+[double]$fallback
        if ($eligible -gt 0) { $r.QuadPct=[math]::Round(100*$used/$eligible,2) }
        if ($used -gt 0 -and $segment.mesh_pair128_narrow_draws_per_present -ne '') {
            $r.QuadNarrowPct=[math]::Round(100*[double]$segment.mesh_pair128_narrow_draws_per_present/$used,2)
        }
        if (!$used) { Add-Content $status "No four-triangle mesh draws recorded in $($segment.Segment)." }
    }
    if ($meta.ProfileGpu -eq 'True') {
        $one=$segment.single_dispatch_clamps_per_present
        $many=$segment.multi_dispatch_clamps_per_present
        if ($one -and $many -and ([double]$one+[double]$many) -gt 0) {
            $r.SingleClampPct=[math]::Round(100*[double]$one/([double]$one+[double]$many),2)
        }
    }
    if ($segment.NativeWindows -gt 0) {
        # These are elapsed CPU sums. Settling can overlap other work.
        foreach ($family in 'GatherFailure','LargestPrepBucket') {
            if ($family -eq 'GatherFailure' -and $meta.ProfileGpu -ne 'True') { continue }
            $list=if ($family -eq 'GatherFailure') { @($fields | Where-Object { $_ -like 'gather_*' }) }
                else { 'prep_lists_us','prep_copy_us','prep_upload_us','prep_objects_us','prep_card_us','prep_close_us' }
            $best=0.0
            foreach ($field in $list) {
                $value=$segment.($field+'_per_present')
                if ($value -and [double]$value -gt $best) { $r[$family]=$field; $best=[double]$value }
            }
        }
    }
    [pscustomobject]$r
}
if ($rows) { $rows | Export-Csv "$Output\test16-paths.csv" -NoTypeInformation }
