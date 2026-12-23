[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if (!(Test-Path "$Output\probe-totals.csv")) { return }
$totals=Import-Csv "$Output\probe-totals.csv" | Select-Object -Last 1
if (!$totals.PSObject.Properties['priority_first_ready_total']) {
    Add-Content "$Output\status.txt" 'INCOMPLETE: Test 10 counters unavailable'
    return
}
[pscustomobject]@{
    RouteKeys=$meta.RouteKeys; Enqueued=$totals.priority_enqueued_total; Promoted=$totals.priority_promoted_total
    ReadyChecks=$totals.priority_first_ready_total; ColdChecks=$totals.priority_first_cold_total
    AdmissionDenials=$totals.pso_admission_denied_total; ShaderErrors=$totals.shader_errors_total
} | Export-Csv "$Output\test10-pipeline.csv" -NoTypeInformation
$rows=foreach ($part in (Get-ChildItem $Output -Directory -Filter 'Manual*')) {
    $path=$part.FullName
    if (!(Test-Path "$path\scene-summary.csv") -or !(Test-Path "$path\bottleneck-windows.csv")) { continue }
    $scene=Import-Csv "$path\scene-summary.csv"
    $all=@(Import-Csv "$path\bottleneck-windows.csv" | Where-Object { $_.Complete -eq 'True' -and [long]$_.native_present_ok_delta -gt 0 })
    $frame=@(Import-Csv "$path\frame-windows.csv" | Where-Object { $_.Complete -eq 'True' })
    $ranked=foreach ($slice in $frame) {
        $win=$all | Where-Object { $_.StartSecond -eq $slice.StartSecond } | Select-Object -First 1
        if (!$win -or $slice.PeakFrameMs -notmatch '^\d+(\.\d+)?$') { continue }
        $entry=[ordered]@{StartSecond=$slice.StartSecond; PeakMs=[double]$slice.PeakFrameMs; P99ms=$slice.P99ms; FramesOver60=$slice.Over60ms}
        foreach ($key in 'MinHeadroomMiB','GpuBusyPct','GpuMeshCSMs','GpuRasterMs','GpuCompactMs','GpuComputeMs',
            'GpuPass39Ms','GpuAmbientMs','GpuDrawsMs','GpuGapsMs','Cpu_mesh_batch_record_ms','Cpu_heap_pick_pass_ms',
            'Cpu_submission_ms','submission_wait_us_p95','residency_us_p95','pso_wait_us_p95','missing_mesh_pso_delta',
            'pressure_paging_delta','PeakSharedBytes','CpuSamples','GpuWindows','OsSamples') { $entry[$key]=$win.$key }
        foreach ($field in 'mesh_scoped_barriers','mesh_global_barriers','ring_full_conflict','slot_remaps',
            'limit_only_flush','direct_output_bytes','mesh_direct_output_bytes','pso_build_us','pressure_peer_wait_us') {
            $key=$field+'_delta'
            $entry[$field+'_per_present']=if ($win.$key -match '^\d+$') {
                [math]::Round([double]$win.$key/[double]$win.native_present_ok_delta,4)
            }
        }
        [pscustomobject]$entry
    }
    if ($ranked) { $ranked | Sort-Object PeakMs -Descending | Export-Csv "$path\peak-windows.csv" -NoTypeInformation }
    $row=[ordered]@{Segment=$part.Name; Scene=$meta.Scene; Profiled=$meta.ProfileGpu; Complete=$scene.Complete
        MeanMs=$scene.MeanFrameMs; P99ms=$scene.P99ms; PeakMs=$scene.PeakFrameMs; FramesOver60=$scene.Over60ms
        Within60Pct=$scene.Within60msPct; MinMarginMiB=$scene.MinHeadroomMiB; NativeWindows=$all.Count
        FullWindows=$frame.Count; AllFramesWithin60Windows=@($frame | Where-Object Over60ms -eq '0').Count}
    if ($all.Count) {
        $n=($all | Measure-Object native_present_ok_delta -Sum).Sum
        foreach ($field in 'tile128_direct','tile128_indirect','mesh_direct_candidates','mesh_indirect_candidates',
            'mesh_direct_output_bytes','mesh_aux_reuse','gather_layout_checks','gather_layout_matches','gather_layout_padded',
            'priority_enqueued','priority_promoted','priority_first_ready','priority_first_cold','small_dispatches','empty_dispatches',
            'large_dispatches','shape_cache_hits','shape_cache_misses','reserve_held','reserve_released_mb','pressure_paging',
            'pressure_refused','pressure_peer_wait_us','missing_mesh_pso') {
            $key=$field+'_delta'
            $valid=@($all | Where-Object { $_.$key -match '^\d+$' })
            $row[$field+'_per_present']=if ($valid.Count -eq $all.Count -and
                ($meta.ProfileGpu -eq 'True' -or $field -notmatch '^(mesh_direct|mesh_indirect|tile128|shape_|small_|empty_|large_)')) {
                [math]::Round(($valid | Measure-Object $key -Sum).Sum/$n,5)
            }
        }
        if ($meta.ProfileGpu -eq 'True' -and $row.tile128_direct_per_present -eq 0 -and $row.tile128_indirect_per_present -eq 0) {
            Add-Content "$Output\status.txt" 'No 128-face coverage. Check mesh compiler fallback before comparing.'
        }
    }
    [pscustomobject]$row
}
if ($rows) { $rows | Export-Csv "$Output\test10-budget.csv" -NoTypeInformation }
