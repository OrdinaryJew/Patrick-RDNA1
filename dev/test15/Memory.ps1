# Preserve window boundaries. Blanks mean missing samples or an ineligible mode.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$diagnostic=$meta.ProfileGpu -eq 'True'
function Get-PatrickRatio15($Amount,$Count,[double]$Scale=1.0) {
    if ($Amount -match '^\d+$' -and $Count -match '^\d+$' -and [double]$Count -gt 0) {
        [math]::Round([double]$Amount*$Scale/[double]$Count,5)
    }
}
function Get-PatrickShare15($Subset,$Other) {
    if ($Subset -match '^\d+$' -and $Other -match '^\d+$') {
        Get-PatrickRatio15 $Subset ([long]$Subset+[long]$Other) 100
    }
}
function Get-PatrickMiB15($Bytes) {
    Get-PatrickRatio15 $Bytes 1048576
}
$summary=foreach ($part in Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*') {
    $file=Join-Path $part.FullName 'bottleneck-windows.csv'
    if (!(Test-Path -LiteralPath $file)) { continue }
    $window=@(Import-Csv -LiteralPath $file)
    $good=@($window | Where-Object { $_.Complete -eq 'True' -and [long]$_.native_present_ok_delta -gt 0 })
    $frames=@{}
    $path=Join-Path $part.FullName 'frame-windows.csv'
    if (Test-Path -LiteralPath $path) {
        foreach ($f in (Import-Csv -LiteralPath $path)) {
            if ($f.Complete -eq 'True') { $frames[[string]$f.StartSecond]=$f }
        }
    }
    $rows=foreach ($w in $good) {
        $frame=$frames[[string]$w.StartSecond]
        $n=$w.native_present_ok_delta
        $s=$w.ram_budget_samples_delta
        [pscustomobject]@{
            Segment=$part.Name; StartSecond=$w.StartSecond; Presents=$n; P99ms=$w.P99ms
            MeanMs=$frame.MeanFrameMs; PeakMs=$frame.PeakFrameMs
            HardwareSamples=$w.OsSamples; MinAvailableMiB=$w.MinAvailableMiB
            PeakWorkingMiB=Get-PatrickMiB15 $w.PeakWorkingSetBytes
            PeakPrivateMiB=Get-PatrickMiB15 $w.PeakPrivateBytes
            SharedGpuMiB=Get-PatrickMiB15 $w.PeakSharedBytes
            PeakSystemCommitPct=$w.PeakSystemCommitPct; PeakPagesInPerSec=$w.PeakSystemPagesInPerSec
            PeakSystemPageReadsPerSec=$w.PeakSystemPageReadsPerSec; BusiestLogicalCpuPct=$w.PeakBusiestLogicalCpuPct
            BudgetSamples=$s; MeanShaderBudgetMiB=Get-PatrickRatio15 $w.ram_budget_mib_delta $s
            MeanShaderCacheMiB=Get-PatrickRatio15 $w.ram_shader_live_bytes_delta $s (1.0/1MB)
            DisabledSamples=$w.ram_pressure_samples_delta
            ShaderHits=$w.ram_shader_hits_delta; ShaderMisses=$w.ram_shader_misses_delta
            ShaderHitPct=Get-PatrickShare15 $w.ram_shader_hits_delta $w.ram_shader_misses_delta
            ShaderHitMiB=Get-PatrickMiB15 $w.ram_shader_hit_bytes_delta
            ShaderHitUs=Get-PatrickRatio15 $w.ram_shader_hit_us_delta $w.ram_shader_hits_delta
            ShaderFileReadTotalUs=$w.ram_shader_read_us_delta
            ShaderAdmitMiB=Get-PatrickMiB15 $w.ram_shader_admit_bytes_delta
            ShaderReleaseMiB=Get-PatrickMiB15 $w.ram_shader_release_bytes_delta
            PriorFrameKeyPct=$(if ($diagnostic) { Get-PatrickRatio15 $w.mesh_prior_frame_keys_delta $w.mesh_direct_keys_delta 100 })
            PriorFrameKeyMiBPerPresent=$(if ($diagnostic) { Get-PatrickRatio15 $w.mesh_prior_key_bytes_delta $n (1.0/1MB) })
            SameFrameKeys=$(if ($diagnostic) { $w.mesh_same_frame_keys_delta })
            KeyConflicts=$(if ($diagnostic) { $w.mesh_key_conflicts_delta })
            IndirectUnknown=$(if ($diagnostic) { $w.mesh_indirect_unresolved_delta })
            PriorArgumentPct=$(if ($diagnostic) { Get-PatrickRatio15 $w.mesh_arg_prior_delta $w.mesh_indirect_unresolved_delta 100 })
            SameFrameArguments=$(if ($diagnostic) { $w.mesh_arg_same_delta })
            ArgumentConflicts=$(if ($diagnostic) { $w.mesh_arg_conflicts_delta })
            SurveyCpuUsPerPresent=$(if ($diagnostic) { Get-PatrickRatio15 $w.mesh_survey_ns_delta $n 0.001 })
            QueueMiBPerPresent=$(if ($diagnostic) { Get-PatrickRatio15 $w.copy_queue_bytes_delta $n (1.0/1MB) })
            CopyRegions=$(if ($diagnostic) { $w.copy_queue_regions_delta })
            CopyLists=$(if ($diagnostic) { $w.copy_queue_lists_delta })
            TileDependencies=$(if ($diagnostic) { $w.copy_tile_dependencies_delta })
            DeclaredReadbackMiB=$(if ($diagnostic) { Get-PatrickMiB15 $w.readback_declared_bytes_delta })
            TextureBarriers=$(if ($diagnostic) { $w.helper_texture_barriers_delta })
            BufferBarriers=$(if ($diagnostic) { $w.helper_buffer_barriers_delta })
            ThreadPaddingPct=$(if ($diagnostic) { Get-PatrickShare15 $w.compute_padded_threads_delta $w.compute_requested_threads_delta })
            ThreadDispatches=$(if ($diagnostic) { $w.compute_thread_dispatches_delta })
            UnknownThreadShapes=$(if ($diagnostic) { $w.compute_unknown_shape_delta })
            ClampedDispatches=$(if ($diagnostic) { $w.compute_clamped_delta })
            MipCpuFootprintUpperMiB=Get-PatrickMiB15 $w.mip_footprint_bytes_delta
            MipGpuFootprintUpperMiB=Get-PatrickMiB15 $w.mip_gpu_footprint_bytes_delta
            MipTargets=$w.mip_targets_delta; MipRecentHits=$w.mip_repeat_targets_delta
            MipTransfers=$w.mip_uploads_delta; GpuMipTransfers=$w.mip_gpu_uploads_delta
            MipCopyRegions=$w.mip_copy_regions_delta; MipWaves=$w.mip_waves_delta; MipWaveBarriers=$w.mip_barriers_delta
            PipelineSharedHitPct=Get-PatrickShare15 $w.pso_shared_hits_delta $w.pso_shared_inserts_delta
            PipelineTrimmed=$w.pso_trimmed_delta; MinVramMarginMiB=$w.MinHeadroomMiB
            PrepP95us=$w.submission_prepare_us_p95; WaitP95us=$w.submission_wait_us_p95
            MeshCSms=$w.GpuMeshCSMs; ComputeMs=$w.GpuComputeMs
        }
    }
    if (!$rows) { continue }
    $rows | Export-Csv "$($part.FullName)\memory-windows.csv" -NoTypeInformation
    $ranked=@($rows | Where-Object { $_.PeakMs -match '^\d+(\.\d+)?$' } | Sort-Object { [double]$_.PeakMs } -Descending)
    if ($ranked.Count) { $ranked | Select-Object -First 3 | Export-Csv "$($part.FullName)\memory-peaks.csv" -NoTypeInformation }
    $totals=@{}
    foreach ($name in 'mesh_prior_frame_keys','mesh_direct_keys','mesh_arg_prior','mesh_indirect_unresolved','compute_requested_threads','compute_padded_threads',
        'ram_shader_hits','ram_shader_misses','ram_budget_samples','ram_pressure_samples','ram_shader_hit_bytes') {
        $key=$name+'_delta'
        $valid=@($good | Where-Object { $_.$key -match '^\d+$' })
        if ($valid.Count -eq $good.Count) { $totals[$name]=[long]($valid | Measure-Object $key -Sum).Sum }
    }
    [pscustomobject]@{
        Segment=$part.Name; Mode=$meta.CaptureMode; Windows=$good.Count; AvailableWindows=$window.Count
        BudgetSamples=$totals.ram_budget_samples; CacheOffSamples=$totals.ram_pressure_samples
        ShaderHits=$totals.ram_shader_hits; ShaderMisses=$totals.ram_shader_misses
        ShaderHitPct=Get-PatrickShare15 $totals.ram_shader_hits $totals.ram_shader_misses
        ShaderHitMiB=Get-PatrickMiB15 $totals.ram_shader_hit_bytes
        PriorFrameKeyPct=$(if ($diagnostic) { Get-PatrickRatio15 $totals.mesh_prior_frame_keys $totals.mesh_direct_keys 100 })
        PriorArgumentPct=$(if ($diagnostic) { Get-PatrickRatio15 $totals.mesh_arg_prior $totals.mesh_indirect_unresolved 100 })
        ThreadPaddingPct=$(if ($diagnostic) { Get-PatrickShare15 $totals.compute_padded_threads $totals.compute_requested_threads })
    }
}
if ($summary) {
    foreach ($segment in $summary) {
        if (!$segment.BudgetSamples) { Add-Content "$Output\status.txt" "No RAM budget samples in $($segment.Segment)." }
        elseif ($segment.CacheOffSamples -eq $segment.BudgetSamples) { Add-Content "$Output\status.txt" "Optional RAM cache disabled throughout $($segment.Segment)." }
        elseif ($null -eq $segment.ShaderHitPct) { Add-Content "$Output\status.txt" "No measurable eligible shader lookups in $($segment.Segment)." }
    }
    $summary | Export-Csv "$Output\test15-memory.csv" -NoTypeInformation
}
