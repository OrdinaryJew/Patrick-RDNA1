[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$status=Join-Path $Output 'status.txt'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '14') { throw 'Expected Test 14 metadata.' }
# PresentMon remains useful even after an interrupted native log.
& "$PSScriptRoot\PeakFrames.ps1" -Output $Output
# Cross-check the raw counter reconstruction against the scene report.
# Incomplete intervals never qualify even if every observed value was fast.
if (Test-Path "$Output\test14-summary.csv") {
    $raw=@(if (Test-Path "$Output\test14-peaks.csv") { Import-Csv "$Output\test14-peaks.csv" })
    $results=@(Import-Csv "$Output\test14-summary.csv")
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
    if ($results.Count) { $results | Export-Csv "$Output\test14-summary.csv" -NoTypeInformation }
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
    'mip_send_us','texture_drain_us','texture_flip_us','mip_burst_us','mip_ops','compute_words_saved','raster_words_saved'
)
& "$PSScriptRoot\..\test12\Analyze.ps1" -Output $Output -ExtraCounters $fields
if (!(Test-Path "$Output\probe-totals.csv")) { return }
$last=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
$missing=@(foreach ($key in ($fields + @('render_tile_ready','render_tile_fallback'))) {
    if ($last.($key+'_total') -notmatch '^\d+$') { $key }
})
if ($missing.Count) {
    Add-Content $status "Incomplete Test 14 counters. Missing $($missing -join ', ')"
    return
}
if ([long]$last.render_tile_fallback_total -gt 0) { Add-Content $status 'Lighting tile failed to compile. Previous resolve requested.' }
elseif (![long]$last.render_tile_ready_total) { Add-Content $status 'No lighting tile initialization recorded.' }
if (!(Test-Path "$Output\test14-budget.csv")) { return }
$rows=foreach ($segment in (Import-Csv "$Output\test14-budget.csv")) {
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
if ($rows) { $rows | Export-Csv "$Output\test14-paths.csv" -NoTypeInformation }
