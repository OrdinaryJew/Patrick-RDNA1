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
            HybridSamples=$w.hybrid_samples_delta
            TightPct=Get-PatrickRatio15 $w.hybrid_tight_delta $w.hybrid_samples_delta 100
            HybridEnabledPct=Get-PatrickRatio15 $w.hybrid_enabled_delta $w.hybrid_samples_delta 100
            MeanFreeMiB=Get-PatrickRatio15 $w.hybrid_free_mib_delta $w.hybrid_samples_delta
            MeanCommitRoomMiB=Get-PatrickRatio15 $w.hybrid_commit_mib_delta $w.hybrid_samples_delta
            MeanWorkingMiB=Get-PatrickRatio15 $w.hybrid_ws_mib_delta $w.hybrid_samples_delta
            MeanLiveMiB=Get-PatrickRatio15 $w.hybrid_live_bytes_delta $w.hybrid_samples_delta (1.0/1MB)
            MeanReservedMiB=Get-PatrickRatio15 $w.hybrid_reserved_bytes_delta $w.hybrid_samples_delta (1.0/1MB)
            SlabUsePct=Get-PatrickRatio15 $w.hybrid_live_bytes_delta $w.hybrid_reserved_bytes_delta 100
            SmallHeapRequests=$w.hybrid_small_heaps_delta
            GrowthDenied=$w.hybrid_growth_denied_delta
            HeapFailed=$w.hybrid_heap_failed_delta
            PlacementFailed=$w.hybrid_placement_failed_delta
            HoldFailed=$w.hybrid_hold_failed_delta
            Ineligible=$w.hybrid_bad_class_delta
            BudgetDenied=$w.hybrid_budget_denied_delta
            PressureDenied=$w.hybrid_pressure_denied_delta
            RamDenied=$w.hybrid_ram_denied_delta
            Placed=$w.hybrid_placed_delta
            PlacedMiB=Get-PatrickMiB15 $w.hybrid_bytes_delta
            LargePlacedMiB=Get-PatrickMiB15 $w.hybrid_large_bytes_delta
            LargeCandidates=$w.hybrid_large_candidates_delta
            LargeCandidateMiB=Get-PatrickMiB15 $w.hybrid_large_candidate_bytes_delta
            PeerReusePct=Get-PatrickShare15 $w.peer_reuse_count_delta $w.peer_new_count_delta
            PeerReusedMiB=Get-PatrickMiB15 $w.peer_reuse_bytes_delta
            PeerTrimMiB=Get-PatrickMiB15 $w.peer_pool_trim_bytes_delta
            PeerHybridTicks=$w.peer_hybrid_ticks_delta
            flags_placed_buffer=$(if ($diagnostic) { $w.flags_placed_buffer_delta })
            flags_placed_texture=$(if ($diagnostic) { $w.flags_placed_texture_delta })
            flags_srv_buffer=$(if ($diagnostic) { $w.flags_srv_buffer_delta })
            flags_srv_mip=$(if ($diagnostic) { $w.flags_srv_mip_delta })
            flags_srv_array=$(if ($diagnostic) { $w.flags_srv_array_delta })
            flags_srv_other=$(if ($diagnostic) { $w.flags_srv_other_delta })
            flags_wrong_type=$(if ($diagnostic) { $w.flags_wrong_type_delta })
            flags_copy_absent=$(if ($diagnostic) { $w.flags_copy_absent_delta })
            flags_extent_invalid=$(if ($diagnostic) { $w.flags_extent_invalid_delta })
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
            PendingMesh=$w.mesh_pending_delta; TerminalMesh=$w.mesh_terminal_delta
            MissedColor=$w.mesh_missed_color_delta; MissedGroups=$w.mesh_missed_groups_delta
            Clipped=$w.indirect_records_clipped_delta; BusyPct=$w.GpuBusyPct
            GpuWindows=$w.GpuWindows; RasterMs=$w.GpuRasterMs; GapMs=$w.GpuGapsMs
            MeshCSms=$w.GpuMeshCSMs; ComputeMs=$w.GpuComputeMs
        }
    }
    if (!$rows) { continue }
    $rows | Export-Csv "$($part.FullName)\memory-windows.csv" -NoTypeInformation
    $ranked=@($rows | Where-Object { $_.PeakMs -match '^\d+(\.\d+)?$' } | Sort-Object { [double]$_.PeakMs } -Descending)
    if ($ranked.Count) { $ranked | Select-Object -First 3 | Export-Csv "$($part.FullName)\memory-peaks.csv" -NoTypeInformation }
    $totals=@{}
    foreach ($name in 'mesh_prior_frame_keys','mesh_direct_keys','mesh_arg_prior','mesh_indirect_unresolved','compute_requested_threads','compute_padded_threads',
        'ram_shader_hits','ram_shader_misses','ram_budget_samples','ram_pressure_samples','ram_shader_hit_bytes',
        'hybrid_samples','hybrid_tight','hybrid_enabled','hybrid_free_mib',
        'hybrid_commit_mib','hybrid_ws_mib','hybrid_live_bytes','hybrid_reserved_bytes',
        'hybrid_small_heaps','hybrid_growth_denied','hybrid_heap_failed','hybrid_placement_failed',
        'hybrid_hold_failed','hybrid_bad_class','hybrid_budget_denied','hybrid_pressure_denied',
        'hybrid_ram_denied','hybrid_placed','hybrid_bytes','hybrid_large_bytes',
        'hybrid_large_candidates','hybrid_large_candidate_bytes','peer_reuse_count','peer_new_count',
        'peer_reuse_bytes','peer_pool_trim_bytes','peer_hybrid_ticks','flags_placed_buffer',
        'flags_placed_texture','flags_srv_buffer','flags_srv_mip','flags_srv_array',
        'flags_srv_other','flags_wrong_type','flags_copy_absent','flags_extent_invalid') {
        $key=$name+'_delta'
        $valid=@($good | Where-Object { $_.$key -match '^\d+$' })
        if ($valid.Count -eq $good.Count) { $totals[$name]=[long]($valid | Measure-Object $key -Sum).Sum }
    }
    [pscustomobject]@{
        Segment=$part.Name; Mode=$meta.CaptureMode; Windows=$good.Count; AvailableWindows=$window.Count
        HybridSamples=$totals.hybrid_samples
        TightPct=Get-PatrickRatio15 $totals.hybrid_tight $totals.hybrid_samples 100
        HybridEnabledPct=Get-PatrickRatio15 $totals.hybrid_enabled $totals.hybrid_samples 100
        MeanFreeMiB=Get-PatrickRatio15 $totals.hybrid_free_mib $totals.hybrid_samples
        MeanCommitRoomMiB=Get-PatrickRatio15 $totals.hybrid_commit_mib $totals.hybrid_samples
        MeanWorkingMiB=Get-PatrickRatio15 $totals.hybrid_ws_mib $totals.hybrid_samples
        MeanLiveMiB=Get-PatrickRatio15 $totals.hybrid_live_bytes $totals.hybrid_samples (1.0/1MB)
        MeanReservedMiB=Get-PatrickRatio15 $totals.hybrid_reserved_bytes $totals.hybrid_samples (1.0/1MB)
        SlabUsePct=Get-PatrickRatio15 $totals.hybrid_live_bytes $totals.hybrid_reserved_bytes 100
        SmallHeapRequests=$totals.hybrid_small_heaps
        GrowthDenied=$totals.hybrid_growth_denied
        HeapFailed=$totals.hybrid_heap_failed
        PlacementFailed=$totals.hybrid_placement_failed
        HoldFailed=$totals.hybrid_hold_failed
        Ineligible=$totals.hybrid_bad_class
        BudgetDenied=$totals.hybrid_budget_denied
        PressureDenied=$totals.hybrid_pressure_denied
        RamDenied=$totals.hybrid_ram_denied
        Placed=$totals.hybrid_placed
        PlacedMiB=Get-PatrickMiB15 $totals.hybrid_bytes
        LargePlacedMiB=Get-PatrickMiB15 $totals.hybrid_large_bytes
        LargeCandidates=$totals.hybrid_large_candidates
        LargeCandidateMiB=Get-PatrickMiB15 $totals.hybrid_large_candidate_bytes
        PeerReusePct=Get-PatrickShare15 $totals.peer_reuse_count $totals.peer_new_count
        PeerReusedMiB=Get-PatrickMiB15 $totals.peer_reuse_bytes
        PeerTrimMiB=Get-PatrickMiB15 $totals.peer_pool_trim_bytes
        PeerHybridTicks=$totals.peer_hybrid_ticks
        flags_placed_buffer=$(if ($diagnostic) { $totals.flags_placed_buffer })
        flags_placed_texture=$(if ($diagnostic) { $totals.flags_placed_texture })
        flags_srv_buffer=$(if ($diagnostic) { $totals.flags_srv_buffer })
        flags_srv_mip=$(if ($diagnostic) { $totals.flags_srv_mip })
        flags_srv_array=$(if ($diagnostic) { $totals.flags_srv_array })
        flags_srv_other=$(if ($diagnostic) { $totals.flags_srv_other })
        flags_wrong_type=$(if ($diagnostic) { $totals.flags_wrong_type })
        flags_copy_absent=$(if ($diagnostic) { $totals.flags_copy_absent })
        flags_extent_invalid=$(if ($diagnostic) { $totals.flags_extent_invalid })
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
        if (!$segment.HybridSamples) { Add-Content "$Output\status.txt" "No valid hybrid memory samples in $($segment.Segment)." }
        elseif ($null -ne $segment.HybridEnabledPct -and $segment.HybridEnabledPct -eq 0) { Add-Content "$Output\status.txt" "Hybrid extension inactive in $($segment.Segment). Check VRAM margin and host pressure." }
        if (!$segment.BudgetSamples) { Add-Content "$Output\status.txt" "No RAM budget samples in $($segment.Segment)." }
        elseif ($segment.CacheOffSamples -eq $segment.BudgetSamples) { Add-Content "$Output\status.txt" "Optional RAM cache disabled throughout $($segment.Segment)." }
        elseif ($null -eq $segment.ShaderHitPct) { Add-Content "$Output\status.txt" "No measurable eligible shader lookups in $($segment.Segment)." }
    }
    $summary | Export-Csv "$Output\test15-memory.csv" -NoTypeInformation
}
