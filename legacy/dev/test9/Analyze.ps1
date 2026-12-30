# Diagnostic attribution only. Never add a child pass to its parent or
# treat an indirect argument cap as the number of GPU thread groups run.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$status=Join-Path $Output 'status.txt'
function Sum-PatrickCounter($Rows,[string]$Field) {
    $v=0L
    $found=$false
    foreach ($r in $Rows) {
        if ($r.$Field -match '^\d+$') { $v+=[long]$r.$Field; $found=$true }
    }
    if ($found) { return $v }
}
function Get-PatrickRatio($Numerator,$Denominator,[double]$Scale=1) {
    if ($null -ne $Numerator -and [double]$Denominator -gt 0) {
        return [math]::Round($Scale*[double]$Numerator/[double]$Denominator,4)
    }
}
function Get-PatrickField($Rows,$Field) {
    $values=@(foreach ($r in $Rows) { if ($r.$Field -match '^-?\d+(\.\d+)?$') { [double]$r.$Field } })
    if ($values.Count) { return [math]::Round(($values | Measure-Object -Average).Average,3) }
}
$rootStats="$Output\probe-totals.csv"
if (!(Test-Path -LiteralPath $rootStats)) {
    Add-Content $status 'Patrick has no native totals. Keep the startup logs.'
    return
}
$totals=Import-Csv -LiteralPath $rootStats
if (!$totals.PSObject.Properties['indirect_compute_calls_total']) {
    Add-Content $status 'Patrick counters missing. Check candidate identity.'
    return
}
$startup=[ordered]@{Trial=$meta.Trial; Measured=$meta.ProfileGpu; RouteKeys=$meta.RouteKeys
    PriorityChecks=$totals.priority_hint_total; PriorityReady=$totals.priority_ready_total
    PriorityCold=$totals.priority_cold_total; AdmissionsDenied=$totals.pso_admission_denied_total
    TotalErrors=$totals.shader_errors_total; TotalMisses=$totals.shader_misses_total}
if (Test-Path -LiteralPath "$Output\shader-summary.csv") {
    $shader=Import-Csv -LiteralPath "$Output\shader-summary.csv"
    foreach ($k in 'LocalScan','MeshPrepared','MeshSkipped','VariantFailures','DriverFailures','Skipped',
        'WorldWaitMs','Startup_shader_misses','World_shader_misses','LargestPipelineSampleIncrease') {
        $startup[$k]=$shader.$k
    }
}
[pscustomobject]$startup | Export-Csv "$Output\pipeline-readiness.csv" -NoTypeInformation
$segments=foreach ($part in (Get-ChildItem -LiteralPath $Output -Directory | Where-Object Name -match '^(Opening|Manual\d+)-\d+$')) {
    $path=$part.FullName
    if (!(Test-Path "$path\bottleneck-windows.csv")) { continue }
    $windows=@(Import-Csv "$path\bottleneck-windows.csv")
    $full=@($windows | Where-Object { $_.Complete -eq 'True' -and [int]$_.native_present_ok_delta -gt 0 })
    $scene=if (Test-Path "$path\scene-summary.csv") { Import-Csv "$path\scene-summary.csv" }
    $gpu=if (Test-Path "$path\gpu-summary.csv") { Import-Csv "$path\gpu-summary.csv" }
    $w=if (Test-Path "$path\workload-summary.csv") { Import-Csv "$path\workload-summary.csv" }
    $shaders=if (Test-Path "$path\compute-pipelines.csv") { Import-Csv "$path\compute-pipelines.csv" }
    $present=Sum-PatrickCounter $full 'native_present_ok_delta'
    $direct=Sum-PatrickCounter $full 'direct_draw_bypass_delta'
    $tile=Sum-PatrickCounter $full 'paired_direct_delta'
    $tileIndirect=Sum-PatrickCounter $full 'paired_indirect_delta'
    $observed=Get-PatrickRatio 1000 $scene.AverageFPS
    $label=if ($part.Name -like 'Opening*') { 'Startup' } else { $meta.Scene }
    $summary=[ordered]@{
        Trial=$meta.Trial; Scene=$label; Segment=$part.Name; Complete=$scene.Complete; Profiled=$meta.ProfileGpu
        Windows=$full.Count; Presents=$present; AverageFPS=$scene.AverageFPS; FrameMs=$observed
        GpuBusyPct=$scene.GpuBusyPct; Worst30sFPS=$scene.Worst30sFPS; MinHeadroomMiB=$scene.MinHeadroomMiB
        Checks=$w.Checks; GpuStatus=$gpu.TimingStatus; CoveragePct=$gpu.CoveragePct
        MeshMs=$gpu.MeshMs; MeshCSMs=$gpu.MeshCSMs; RasterMs=$gpu.RasterMs; CompactMs=$gpu.CompactMs
        ComputeMs=$gpu.ComputeMs; AmbientMs=$gpu.AmbientMs; DrawsMs=$gpu.DrawsMs; GapsMs=$gpu.GapsMs
        DirectBypassPerPresent=Get-PatrickRatio $direct $present
        DirectIndicesPerPresent=Get-PatrickRatio (Sum-PatrickCounter $full 'direct_indices_delta') $present
        PipelineMisses=$w.missing_mesh_pso; MissedDepth=$w.mesh_missed_depth; MissedColor=$w.mesh_missed_color
        MeanQueueAtMiss=Get-PatrickRatio (Sum-PatrickCounter $full 'queue_depth_sum_delta') (Sum-PatrickCounter $full 'queue_depth_samples_delta')
        SaturatedPct=Get-PatrickRatio (Sum-PatrickCounter $full 'reserve_saturated_delta') (Sum-PatrickCounter $full 'pressure_ticks_delta') 100
        AtLeast1GiBPct=Get-PatrickRatio (Sum-PatrickCounter $full 'reserve_safe_delta') (Sum-PatrickCounter $full 'pressure_ticks_delta') 100
        WindowsWithOSMemory=@($full | Where-Object { $_.PeakDedicatedBytes -match '^\d+$' }).Count
        ShaderErrors=Sum-PatrickCounter $full 'shader_errors_delta'
        ShaderMisses=Sum-PatrickCounter $full 'shader_misses_delta'
    }
    # Require simultaneous speed and minimum budget margin. Keep missing samples separate.
    if ($label -eq 'Driving') {
        $both=@($full | Where-Object { $_.FPS -match '^\d+(\.\d+)?$' -and $_.MinHeadroomMiB -match '^-?\d+(\.\d+)?$' })
        $summary.JointWindows=$both.Count
        $summary.UnmeasuredWindows=@($windows | Where-Object Complete -eq 'True').Count - $both.Count
        foreach ($goal in 15,20) {
            $summary["WindowsAt${goal}And1GiB"]=if ($both.Count) {
                @($both | Where-Object { [double]$_.FPS -ge $goal -and [double]$_.MinHeadroomMiB -ge 1024 }).Count
            }
        }
    }
    if ($label -eq 'Driving' -and $scene.Complete -eq 'True' -and $observed) {
        $summary.ReductionFor15Ms=[math]::Round([math]::Max(0.0,$observed-1000.0/15),2)
        $summary.ReductionFor20Ms=[math]::Round([math]::Max(0.0,$observed-50.0),2)
    } else { $summary.ReductionFor15Ms=$null; $summary.ReductionFor20Ms=$null }
    if ($meta.ProfileGpu -eq 'True') {
        $summary.PairedDirectPerPresent=Get-PatrickRatio $tile $present
        $summary.PairedIndirectPerPresent=Get-PatrickRatio $tileIndirect $present
        foreach ($key in 'mesh_faces128','mesh_faces256','mesh_otherfaces','dispatch_tiny','dispatch_medium','dispatch_large',
            'indirect_compute_calls','indirect_compute_parts','indirect_compute_counted','indirect_split_calls','indirect_split_full','indirect_post_clamp') {
            $summary["${key}_per_present"]=Get-PatrickRatio (Sum-PatrickCounter $full ($key+'_delta')) $present
        }
        $cost=foreach ($id in '39f0','8bbc','df11','2dc3') {
            $pass=$shaders | Where-Object Shader -like "$id*" | Select-Object -First 1
            $calls=Sum-PatrickCounter $full "calls_${id}_delta"
            $ind=Sum-PatrickCounter $full "indirect_${id}_delta"
            $parts=Sum-PatrickCounter $full "indirect_${id}_parts_delta"
            [pscustomobject]@{
                Program=$id; TimeMsPerFrame=$pass.MsPerFrame; Status=$gpu.TimingStatus
                DirectCallsPerPresent=Get-PatrickRatio $calls $present
                DirectGroupsPerCall=Get-PatrickRatio (Sum-PatrickCounter $full "groups_${id}_delta") $calls
                IndirectCallsPerPresent=Get-PatrickRatio $ind $present
                HostPartsPerIndirect=Get-PatrickRatio $parts $ind
            }
        }
        $cost | Export-Csv "$path\dispatch-costs.csv" -NoTypeInformation
    }
    if ($full.Count -ge 6) {
        $take=[int][math]::Floor($full.Count/3)
        $sorted=@($full | Sort-Object { [double]$_.FPS })
        $slow=$sorted[0..($take-1)]
        $fast=$sorted[(-$take)..(-1)]
        $contrast=foreach ($field in 'FPS','P99ms','MinHeadroomMiB','GpuBusyPct','GpuMainMs','GpuComputeMs','GpuPass39Ms','GpuMeshCSMs',
            'GpuRasterMs','GpuCompactMs','GpuAmbientMs','GpuDrawsMs','GpuGapsMs','MsCPUBusyP50','MsGPUWaitP50','MsGPUTimeP50',
            'Cpu_mesh_batch_record_ms','Cpu_mesh_batch_record_calls','Cpu_heap_pick_pass_ms','Cpu_heap_upload_send_ms',
            'Cpu_submission_ms','Cpu_list_recycle_ms','PeakPrivateBytes','PeakWorkingSetBytes','PeakSharedBytes','PeakSystemPagesInPerSec','pso_wait_us_p95','submission_wait_us_p95','residency_us_p95',
            'missing_mesh_pso_delta','pressure_low_delta','queue_over64_delta','shader_errors_delta','pso_build_us_delta') {
            $a=Get-PatrickField $slow $field
            $b=Get-PatrickField $fast $field
            $diff=if ($null -ne $a -and $null -ne $b) { [math]::Round($a-$b,3) }
            [pscustomobject]@{Field=$field; WindowsPerGroup=$take; SlowThird=$a; FastThird=$b; Difference=$diff}
        }
        $contrast | Export-Csv "$path\slow-vs-fast.csv" -NoTypeInformation
    }
    if ($meta.Trial -eq 'PatrickTile' -and $meta.ProfileGpu -eq 'True' -and $label -eq 'Driving' -and $full.Count -and !($tile+$tileIndirect)) {
        Add-Content $status 'No paired geometry recorded in this drive. Check fallback and layout coverage.'
    }
    [pscustomobject]$summary
}
if ($segments) { $segments | Export-Csv "$Output\test$($meta.Generation)-evidence.csv" -NoTypeInformation }
