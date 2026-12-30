[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string[]]$ExtraCounters=@())
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if (!(Test-Path "$Output\probe-totals.csv")) { return }
$totals=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
if (!$totals.PSObject.Properties['priority_first_ready_total']) {
    Add-Content "$Output\status.txt" "INCOMPLETE: Test $($meta.Generation) counters unavailable"
    return
}
[pscustomobject]@{
    RouteKeys=$meta.RouteKeys; Enqueued=$totals.priority_enqueued_total; Promoted=$totals.priority_promoted_total
    ReadyChecks=$totals.priority_first_ready_total; ColdChecks=$totals.priority_first_cold_total
    AdmissionDenials=$totals.pso_admission_denied_total; ShaderErrors=$totals.shader_errors_total
} | Export-Csv "$Output\test$($meta.Generation)-pipeline.csv" -NoTypeInformation
$rows=foreach ($part in (Get-ChildItem $Output -Directory -Filter 'Manual*')) {
    $path=$part.FullName
    if (!(Test-Path "$path\scene-summary.csv") -or !(Test-Path "$path\bottleneck-windows.csv")) { continue }
    $scene=Import-Csv "$path\scene-summary.csv"
    $all=@(Import-Csv "$path\bottleneck-windows.csv" | Where-Object { $_.Complete -eq 'True' -and [long]$_.native_present_ok_delta -gt 0 })
    $frame=@(Import-Csv "$path\frame-windows.csv" | Where-Object { $_.Complete -eq 'True' })
    $ranked=foreach ($slice in $frame) {
        $win=$all | Where-Object { $_.StartSecond -eq $slice.StartSecond } | Select-Object -First 1
        if (!$win -or $slice.PeakFrameMs -notmatch '^\d+(\.\d+)?$') { continue }
        $entry=[ordered]@{StartSecond=$slice.StartSecond; MeanMs=$slice.MeanFrameMs; PeakMs=[double]$slice.PeakFrameMs; P99ms=$slice.P99ms; FramesOver60=$slice.Over60ms}
        foreach ($key in 'MinHeadroomMiB','GpuBusyPct','GpuMainMs','GpuPrepareMs','GpuMeshCSMs','GpuRasterMs','GpuCompactMs','GpuComputeMs',
            'GpuPass39Ms','GpuAmbientMs','GpuDrawsMs','GpuGapsMs','Cpu_mesh_batch_record_ms','Cpu_heap_pick_pass_ms',
            'Cpu_submission_ms','submission_wait_us_p95','residency_us_p95','pso_wait_us_p95','missing_mesh_pso_delta',
            'pressure_paging_delta','PeakSharedBytes','CpuSamples','GpuWindows','OsSamples') { $entry[$key]=$win.$key }
        foreach ($field in ($ExtraCounters + @('mesh_scoped_barriers','mesh_global_barriers','ring_full_conflict','slot_remaps',
            'arena_batches','arena_output','arena_index','arena_transitions_saved','arg_arenas','arg_transitions_saved','narrow_direct','narrow_indirect',
            'narrow_direct_bytes_saved','wide_ordered','pass39_groups','pass8b_groups','pass2d_groups','passdf_groups',
            'other_compute_groups','broad_dispatches','heap_candidates','heap_written',
            'limit_only_flush','direct_output_bytes','mesh_direct_output_bytes','pso_build_us','pressure_peer_wait_us'))) {
            if ($meta.Generation -in '15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $meta.ProfileGpu -ne 'True' -and
                $field -match '^(assets20_(stable|gpu)|gather20_|assets21_|gather21_|assets22_|compute22_|assets18_|mesh_(direct_key|prior_|arg_|same_|key_|indirect_unresolved|survey_)|compute_(requested|padded|unknown|clamped|thread_)|copy_queue_|copy_tile_|readback_declared_|helper_|flags_)') { continue }
            $key=$field+'_delta'
            $entry[$field+'_per_present']=if (($meta.ProfileGpu -eq 'True' -or $field -notmatch 'groups$|broad_dispatches|^prep_|^pass(19|91)_|^gather_.*(missing|mismatch)|_dispatch_clamps$') -and $win.$key -match '^\d+$') {
                [math]::Round([double]$win.$key/[double]$win.native_present_ok_delta,4)
            }
        }
        [pscustomobject]$entry
    }
    if ($ranked) {
        $ranked | Sort-Object { [double]$_.MeanMs } -Descending | Export-Csv "$path\mean-windows.csv" -NoTypeInformation
        $ranked | Sort-Object PeakMs -Descending | Export-Csv "$path\peak-windows.csv" -NoTypeInformation }
    $row=[ordered]@{Segment=$part.Name; Scene=$meta.Scene; Profiled=$meta.ProfileGpu; Complete=$scene.Complete
        MeanMs=$scene.MeanFrameMs; MeanWithin60=$scene.MeanWithin60; P99ms=$scene.P99ms; PeakMs=$scene.PeakFrameMs; FramesOver60=$scene.Over60ms
        Within60Pct=$scene.Within60msPct; MinMarginMiB=$scene.MinHeadroomMiB; NativeWindows=$all.Count
        MeanWithin60Windows=@($frame | Where-Object MeanWithin60 -eq 'True').Count
        FullWindows=$frame.Count; AllFramesWithin60Windows=@($frame | Where-Object Over60ms -eq '0').Count}
    if ($all.Count) {
        $n=($all | Measure-Object native_present_ok_delta -Sum).Sum
        foreach ($field in ($ExtraCounters + @('tile128_direct','tile128_indirect','mesh_direct_candidates','mesh_indirect_candidates',
            'mesh_direct_output_bytes','mesh_aux_reuse','gather_layout_checks','gather_layout_matches','gather_layout_padded',
            'priority_enqueued','priority_promoted','priority_first_ready','priority_first_cold','small_dispatches','empty_dispatches',
            'arena_batches','arena_output','arena_index','arena_transitions_saved','arg_arenas','arg_transitions_saved','narrow_direct','narrow_indirect',
            'narrow_direct_bytes_saved','wide_ordered','pass39_groups','pass8b_groups','pass2d_groups','passdf_groups',
            'other_compute_groups','broad_dispatches','heap_candidates','heap_written',
            'large_dispatches','shape_cache_hits','shape_cache_misses','reserve_held','reserve_released_mb','pressure_paging',
            'pressure_refused','pressure_peer_wait_us','missing_mesh_pso'))) {
            if ($meta.Generation -in '15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $meta.ProfileGpu -ne 'True' -and
                $field -match '^(assets20_(stable|gpu)|gather20_|assets21_|gather21_|assets22_|compute22_|assets18_|mesh_(direct_key|prior_|arg_|same_|key_|indirect_unresolved|survey_)|compute_(requested|padded|unknown|clamped|thread_)|copy_queue_|copy_tile_|readback_declared_|helper_|flags_)') { continue }
            $key=$field+'_delta'
            $valid=@($all | Where-Object { $_.$key -match '^\d+$' })
            $row[$field+'_per_present']=if ($valid.Count -eq $all.Count -and
                ($meta.ProfileGpu -eq 'True' -or $field -notmatch '^(prep_|pass19_|pass91_|gather_.*(missing|mismatch)|single_dispatch_clamps|multi_dispatch_clamps|mesh_direct|mesh_indirect|tile128|shape_|pass39_groups|pass8b_groups|pass2d_groups|passdf_groups|other_compute_groups|broad_dispatches|small_|empty_|large_)')) {
                [math]::Round(($valid | Measure-Object $key -Sum).Sum/$n,5)
            }
        }
        if ($null -ne $row.narrow_direct_per_present -and $null -ne $row.narrow_indirect_per_present -and $null -ne $row.wide_ordered_per_present) {
            $short=$row.narrow_direct_per_present+$row.narrow_indirect_per_present
            $total=$short+$row.wide_ordered_per_present
            if ($total -gt 0) { $row.NarrowOrderedPct=[math]::Round(100*$short/$total,2) }
        }
        if ($meta.ProfileGpu -eq 'True' -and $row.tile128_direct_per_present -eq 0 -and $row.tile128_indirect_per_present -eq 0) {
            Add-Content "$Output\status.txt" 'No 128-face coverage. Check mesh compiler fallback before comparing.'
        }
    }
    [pscustomobject]$row
}
if ($rows) { $rows | Export-Csv "$Output\test$($meta.Generation)-budget.csv" -NoTypeInformation }

if ($meta.ProfileGpu -ne 'True') { return }
$sensors=@()
if (Test-Path "$Output\amd-adlx.csv") {
    $sensors=@(Import-Csv "$Output\amd-adlx.csv" | Where-Object { $_.UtcMs -match '^\d+$' -and $_.Adapter -match '^\d+$' })
}
if (!$sensors.Count) {
    Add-Content "$Output\status.txt" 'AMD ADLX unavailable. See amd-status.txt. PresentMon timings are independent.'
    return
}
foreach ($part in (Get-ChildItem $Output -Directory -Filter 'Manual*')) {
    $path=$part.FullName
    if (!(Test-Path "$path\bottleneck-windows.csv")) { continue }
    $joined=foreach ($w in (Import-Csv "$path\bottleneck-windows.csv")) {
        if ($w.Complete -ne 'True' -or !$w.UTCms) { continue }
        $from=[double]$w.UTCms
        $groups=$sensors | Where-Object { [double]$_.UtcMs -ge $from -and [double]$_.UtcMs -lt ($from+10000) } | Group-Object Adapter
        foreach ($group in $groups) {
            $item=[ordered]@{ StartSecond=$w.StartSecond; Adapter=$group.Name; Samples=$group.Count
                GPUmainMs=$w.GpuMainMs; ComputeMs=$w.GpuComputeMs; MeshCsMs=$w.GpuMeshCSMs; RasterMs=$w.GpuRasterMs
                FPS=$w.FPS; P99ms=$w.P99ms; PresentBusyPct=$w.GpuBusyPct }
            foreach ($key in 'BusyPct','CoreMHz','MemoryMHz','EdgeC','HotspotC','PowerW','FanRPM','VramMB') {
                $values=@(foreach ($sample in $group.Group) {
                    if ($sample.$key -match '^-?\d+(\.\d+)?$') { [double]$sample.$key }
                })
                $item[$key+'Avg']=if ($values.Count) { [math]::Round(($values | Measure-Object -Average).Average,2) }
                $item[$key+'Max']=if ($values.Count) { ($values | Measure-Object -Maximum).Maximum }
            }
            [pscustomobject]$item
        }
    }
    if ($joined) { $joined | Export-Csv "$path\amd-windows.csv" -NoTypeInformation }
    else { Add-Content "$Output\status.txt" "AMD samples did not overlap $($part.Name)" }
}
