# All processing happens after game exit. Preserve raw rows for independent checks.
param([string]$Dir,[long]$Start,[object[]]$Frames,[object[]]$Ram,[object[]]$Cpu,
      [object[]]$Events,[string]$Trial,[bool]$Profiled,[bool]$Version2)
$ErrorActionPreference = 'Stop'
$parent = Split-Path $Dir -Parent
$status = Join-Path $parent 'status.txt'
$label = Split-Path $Dir -Leaf
if ($Frames.Count -lt 2) { Add-Content $status "$label missing native coverage"; return }
$first = $Frames[0]
$last = $Frames[-1]
$measured = [long]$last.native_present_ok_total - [long]$first.native_present_ok_total
if ($measured -le 0) { Add-Content $status "$label invalid present count"; return }
$audit = $null -ne $first.PSObject.Properties['spare_conflict_total']
$issues = [Collections.Generic.List[string]]::new()
$obsSamples = @($Ram | Where-Object obs_open -eq '1').Count
$known = @($Ram | Where-Object { $_.obs_open -in '0','1' }).Count
if ($obsSamples) { $issues.Add('OBS open during capture') }
if ($Version2 -and (!$known -or $known -lt $Ram.Count)) { $issues.Add('Recorder sampling incomplete') }
$six = $Trial -in 'Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified'
$five = $six -or $Trial -in 'Foundation','Compute','Combined'
$four = $five -or $Trial -in 'Replay','Fusion'
if ($four -and (!$audit -or !$first.PSObject.Properties['shader_hits_total'])) { $issues.Add('Incomplete Test 4 schema') }
if ($Version2 -and !$four -and $Profiled -ne $audit) { $issues.Add('Probe schema mismatch') }
$recorder = Join-Path $parent 'capture-status.txt'
if (Test-Path -LiteralPath $recorder) {
    $exit = Get-Content $recorder -Raw | ConvertFrom-StringData
    if ($exit.ForcedStop -eq 'True' -or ($exit.PresentMonExit -and $exit.PresentMonExit -ne '0')) {
        $issues.Add('Recorder stopped abnormally')
    }
} elseif ($Version2) { $issues.Add('No recorder status') }
$stats = [ordered]@{
    Trial=$Trial; ProfileGpu=$Profiled; DiagnosticCounters=$audit; NativePresents=$measured
    ObsOpenSamples=$obsSamples; ObsKnownSamples=$known
}
if ($Ram.Count -gt 1 -and $Ram[-1].process_cpu_ms -and $Ram[0].pid -eq $Ram[-1].pid) {
    $span = [long]$Ram[-1].utc_ms - [long]$Ram[0].utc_ms
    if ($span -gt 0) {
        $stats.MeanCpuCores = [math]::Round(([long]$Ram[-1].process_cpu_ms - [long]$Ram[0].process_cpu_ms) / $span,3)
    }
}
$wall = [long]$last.utc_ms - [long]$first.utc_ms
$stats.ClockDriftMs = [math]::Round($wall - ([long]$last.elapsed_us - [long]$first.elapsed_us)/1000.0,2)
if ([math]::Abs($stats.ClockDriftMs) -gt 250) { $issues.Add('Native clock discontinuity') }
$delta = @{}
foreach ($key in $first.PSObject.Properties.Name) {
    if ($key -notlike '*_total') { continue }
    $d = [long]$last.$key - [long]$first.$key
    if ($d -lt 0) { $issues.Add("Counter reset $key") }
    $delta[$key.Replace('_total','')] = $d
}
if ((Test-Path -LiteralPath "$parent\active-profile.txt") -and (Get-Content -LiteralPath "$parent\active-profile.txt") -match '^Generation=(?:1[6789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$') {
    foreach ($field in 'generated_present_ok','present_nonzero') {
        $wire=$field+'_total'
        $property=if ($field -eq 'generated_present_ok') { 'GeneratedPresents' } else { 'NonzeroPresents' }
        $stats[$property]=if ($first.$wire -match '^\d+$' -and $last.$wire -match '^\d+$') { $delta[$field] }
    }
}
if ($delta.generated_present_ok -or $delta.present_nonzero) { $issues.Add('Generated frames or nonzero presents') }
if ($delta.mesh_batches) { $stats.ItemsPerBatch = [math]::Round($delta.mesh_items / $delta.mesh_batches,3) }
if ($delta.slot_conflicts) { $stats.RemapPct = [math]::Round(100.0*$delta.slot_remaps / $delta.slot_conflicts,3) }
if ($audit) {
    $stats.RingSlots = [int]$last.ring_slots
    $stats.BatchLimit = [int]$last.batch_limit
    $stats.SlotOutputKiB = [long]$last.slot_output_bytes / 1KB
    $stats.SlotCompactKiB = [long]$last.slot_compact_bytes / 1KB
    if (!$stats.RingSlots -or $first.ring_slots -ne $last.ring_slots) { $issues.Add('Ring unavailable or changed') }
    $capacity = [math]::Min($stats.RingSlots,$stats.BatchLimit)
    if ($capacity -and $delta.mesh_batches) {
        $stats.FillPct = [math]::Round(100.0*$delta.mesh_items/($capacity*$delta.mesh_batches),2)
    }
    $stats.ConflictResidual = $delta.slot_conflicts - $delta.ring_full_conflict - $delta.limit_conflict - $delta.spare_conflict
    $stats.ItemResidual = $delta.mesh_items - $delta.queued_direct - $delta.queued_indirect
    $stats.BatchResidual = $delta.mesh_batches - $delta.batch_1 - $delta.batch_2_4 - $delta.batch_5_8 - $delta.batch_9_16 - $delta.batch_17_plus
    if ($delta.spare_conflict) { $stats.SpareRemapPct = [math]::Round(100.0*$delta.slot_remaps/$delta.spare_conflict,2) }
    # Atomic snapshots can straddle a batch, so expose small differences and flag material ones.
    if ([math]::Abs($stats.ItemResidual) -gt 256 -or [math]::Abs($stats.BatchResidual) -gt 32 -or
        [math]::Abs($stats.ConflictResidual) -gt 32) { $issues.Add('Check inconsistent counter totals') }
    if ($delta.gpu_marks_lost -or $delta.gpu_stamp_alloc_failed) { $issues.Add('GPU timestamps incomplete') }
    # T35 recorded its own experimental omissions. Only that exact match is
    # intentional. Test 36 and every full-effects run still require zero.
    $unexpectedShadows=$delta.shadow_skips
    if ($unexpectedShadows -and $delta.speed35_shadows -eq $unexpectedShadows -and
        $delta.speed35_combined -gt 0 -and (Test-Path -LiteralPath "$parent\active-profile.txt")) {
        $meta35=Get-Content "$parent\active-profile.txt" -Raw | ConvertFrom-StringData
        if ($meta35.Generation -eq '35' -and $meta35.SpeedMode -in 'Rotate','Combined') {
            $stats.PlannedShadowCuts35=$unexpectedShadows
            $unexpectedShadows=0
        }
    }
    if ($delta.duplicate_slots -or $delta.direct_failed -or $delta.indirect_failed -or $delta.missing_mesh_pso -or $unexpectedShadows) {
        $issues.Add('Review mesh submission failures or skipped work')
    }
    foreach ($k in 'ring_full_conflict','limit_conflict','spare_conflict','limit_only_flush','external_flush','batch_full_slots',
        'batch_1','batch_2_4','batch_5_8','batch_9_16','batch_17_plus','queued_direct','queued_indirect','direct_groups',
        'indirect_cap_groups','compact_too_large','ordered_no_guard','nonindexed_items','fused_items','pre_om_changes',
        'cs_changes','gfx_changes','direct_chunks','immediate_direct','immediate_indirect','fast_direct','fast_indirect',
        'cs_pipeline_missing','cs_bind_failed','cs_policy_skips','cs_builder_skips') {
        $stats[$k+'_per_frame'] = [math]::Round($delta[$k]/$measured,4)
    }
    foreach ($k in 'duplicate_slots','direct_failed','indirect_failed','missing_mesh_pso','indirect_records_clipped',
        'resolve_cs_failed','resolve_gfx_failed','shadow_skips','gpu_marks_lost','gpu_stamp_alloc_failed') { $stats[$k] = $delta[$k] }
    if ($six) {
        foreach ($key in 'mesh_unbound','mesh_pending','mesh_terminal','mesh_amd_policy','mesh_late_ready','mesh_recovered',
                'mesh_poll_us','mesh_missed_groups','mesh_missed_depth','mesh_missed_color','mesh_prewarm','mesh_queued','mesh_building','mesh_idle') {
            if (!$delta.ContainsKey($key)) { $issues.Add("Missing Test 6 probe $key") }
            $stats[$key] = $delta[$key]
        }
        $stats.MeshPollMsPerFrame = [math]::Round([double]$delta.mesh_poll_us / (1000*$measured),5)
        $stats.MeshValidation = if ($Trial -eq 'PatrickUnified') { if ((Get-Content "$parent\active-profile.txt") -contains 'Generation=20') { 'Patrick Mesh 20' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=19') { 'Patrick Mesh 19' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=18') { 'Patrick Mesh 18' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=17') { 'Patrick Mesh 17' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=16') { 'Patrick Mesh 16' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=15') { 'Patrick Mesh 15' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=14') { 'Patrick Mesh 14' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=13') { 'Patrick Mesh 13' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=12') { 'Patrick Mesh 12' } elseif ((Get-Content "$parent\active-profile.txt") -contains 'Generation=11') { 'Patrick Mesh 11' } else { 'Patrick Mesh 10' } } elseif ($Trial -in 'PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') { 'Patrick Mesh 9' } elseif ($Trial -in 'PatrickCore','PatrickLean','PatrickTune') { 'Patrick Mesh 8' } elseif ($Trial -in 'PatrickRender','PatrickMesh') { 'Patrick Mesh' } elseif ($Trial -eq 'Performance') { 'Scalar' } else { 'Shared' }
        $stats.MeshResidual = [long]$delta.mesh_pending + $delta.mesh_terminal + $delta.mesh_unbound + $delta.mesh_amd_policy +
            $delta.mesh_late_ready - $delta.mesh_recovered - $delta.mesh_host_absent
        if ([math]::Abs($stats.MeshResidual) -gt 2) { $issues.Add('Check mesh outcome totals') }
    }
    if ($five) {
        if (!$delta.ContainsKey('mesh_shared_unavailable')) { $issues.Add('Missing Test 5 probes') }
        foreach ($key in 'mesh_host_absent','mesh_without_emulation','mesh_quad_fallback','mesh_shared_layout','mesh_scalar_layout') {
            $stats[$key] = $delta[$key]
        }
        if ([long]$last.mesh_shared_unavailable_total) { $issues.Add('Mesh validation shader unavailable') }
        foreach ($key in '39f0','22f4','776d','fd46','87df') {
            $calls = [long]$delta['calls_'+$key]
            $stats['calls_'+$key+'_per_frame'] = [math]::Round($calls/$measured,4)
            if ($calls) { $stats['groups_'+$key+'_per_call'] = [math]::Round($delta['groups_'+$key]/$calls,2) }
        }
    }
    if ($four) {
        foreach ($field in 'gfx_partial','gfx_views_saved','gfx_constants_saved','gfx_layout_reject','mesh_transition_calls',
            'mesh_transitions','mesh_scoped_uavs','mesh_global_barriers','mesh_pow2','mesh_special','mesh_other') {
            $stats[$field+'_per_frame'] = [math]::Round($delta[$field]/$measured,4)
        }
        foreach ($field in 'descriptor_draw_oob','descriptor_write_oob','descriptor_wrong_heap','shader_hits','shader_misses',
            'shader_store_errors','base_misses','quad_misses','lean_misses','lean_quad_misses','shader_errors','shader_audit_errors') {
            $stats[$field] = $delta[$field]
        }
        if ($delta.shader_store_errors -or $delta.shader_audit_errors) { $issues.Add('Shader cache or audit write failed') }
        if ($delta.descriptor_draw_oob -or $delta.descriptor_wrong_heap) { Add-Content $status "$label descriptor requests require a visual check" }
    }
    $stats.DirectReservedMiBPerFrame = [math]::Round($delta.direct_output_bytes/1MB/$measured,3)
    $stats.IndirectCapMiBPerFrame = [math]::Round($delta.indirect_cap_bytes/1MB/$measured,3)
}
$pm = @{}
if (Test-Path "$Dir/frame-windows.csv") {
    foreach ($row in (Import-Csv "$Dir/frame-windows.csv")) { $pm[[int]$row.StartSecond] = $row }
}
$offset = 0.0
if ($pm.ContainsKey(0)) { $offset = [double]$pm[0].FirstPresentMs }
$groups = @{}
$maxGap = 0
$prev = [long]$first.utc_ms
foreach ($r in $Frames) {
    $ms = [long]$r.utc_ms
    $gap = $ms - $prev
    if ($gap -gt $maxGap) { $maxGap = $gap }
    if ($gap -lt -5) { $issues.Add('Native time moved backwards'); break }
    $prev = $ms
    $bin = [int]([math]::Floor(($ms-$Start-$offset)/10000.0)*10)
    if ($bin -lt 0) { continue }
    if (!$groups.ContainsKey($bin)) { $groups[$bin] = [Collections.Generic.List[object]]::new() }
    $groups[$bin].Add($r)
}
$stats.MaxSampleGapMs = $maxGap
if ($maxGap -gt 2000) { $issues.Add('Native sample gap above two seconds') }
$stats.Checks = if ($issues.Count) { $issues -join ' / ' } else { 'OK' }
if ($issues.Count) { Add-Content $status "$label $($stats.Checks)" }
[pscustomobject]$stats | Export-Csv "$Dir/workload-summary.csv" -NoTypeInformation

function Get-MeshInterval($Rows, $Tag) {
    if ($Rows.Count -lt 2) { return }
    $a = $Rows[0]
    $b = $Rows[-1]
    $n = [long]$b.native_present_ok_total - [long]$a.native_present_ok_total
    if ($n -le 0) { return }
    $result = [ordered]@{Window=$Tag; FromUtcMs=$a.utc_ms; ToUtcMs=$b.utc_ms; Presents=$n}
    foreach ($name in 'mesh_batches','mesh_items','mesh_indexed_draws','mesh_fused_draws','mesh_scoped_barriers',
        'mesh_args_global','slot_conflicts','slot_remaps','cross_pso_skips','depth_mesh','dropped_draws','uav_refused',
        'groups_39f0','groups_22f4','split_parts_avoided','ring_full_conflict','spare_conflict','batch_full_slots',
        'compact_too_large','ordered_no_guard','nonindexed_items','direct_failed','indirect_failed','duplicate_slots','gpu_marks_lost',
        'gfx_partial','gfx_views_saved','gfx_constants_saved','gfx_layout_reject','mesh_transition_calls','mesh_transitions',
        'mesh_scoped_uavs','mesh_global_barriers','descriptor_draw_oob','descriptor_write_oob','descriptor_wrong_heap',
        'mesh_pending','mesh_amd_policy','mesh_terminal','mesh_recovered','mesh_missed_depth','mesh_missed_color',
        'mesh_host_absent','mesh_without_emulation','mesh_quad_fallback','mesh_shared_layout','mesh_scalar_layout',
        'calls_39f0','calls_22f4','calls_776d','groups_776d','calls_fd46','groups_fd46','calls_87df','groups_87df',
        'shader_hits','shader_misses','shader_errors','mesh_pow2','mesh_special','mesh_other') {
        $key = $name + '_total'
        if ($a.PSObject.Properties[$key]) { $result[$name+'_per_frame'] = [math]::Round(([long]$b.$key - [long]$a.$key)/$n,4) }
    }
    $peak = 0L
    $minimum = $null
    $worst = 0L
    foreach ($row in $Rows) {
        if ([long]$row.frame_us -gt $worst) { $worst = [long]$row.frame_us }
        if (!$row.local_budget_bytes) { continue }
        $headroom = [long]$row.local_budget_bytes - [long]$row.local_used_bytes
        if ($null -eq $minimum -or $headroom -lt $minimum) { $minimum = $headroom }
        if ([long]$row.local_used_bytes -gt $peak) { $peak = [long]$row.local_used_bytes }
    }
    $result.WorstNativeMs = $worst / 1000.0
    $result.MinNativeHeadroomMiB = $null
    $result.PeakNativeMiB = $null
    if ($null -ne $minimum) {
        $result.MinNativeHeadroomMiB = [math]::Round($minimum/1MB,1)
        $result.PeakNativeMiB = [math]::Round($peak/1MB,1)
    }
    [pscustomobject]$result
}
$timeline = foreach ($sec in ($groups.Keys | Sort-Object)) {
    $data = Get-MeshInterval $groups[$sec] $sec
    if (!$data) { continue }
    $w = $pm[$sec]
    $data | Select-Object *,@{n='PresentFPS';e={$w.FPS}},@{n='GpuBusyPct';e={$w.GpuBusyPct}},@{n='P99ms';e={$w.P99ms}},@{n='Complete';e={$w.Complete}}
}
if ($timeline) { $timeline | Export-Csv "$Dir/workload-windows.csv" -NoTypeInformation }
$near = foreach ($e in $Events) {
    $at = [DateTimeOffset]::Parse($e.UTC).ToUnixTimeMilliseconds()
    if ($at -lt [long]$first.utc_ms -or $at -gt [long]$last.utc_ms) { continue }
    foreach ($side in -1,0) {
        $low = $at + 2000*$side
        $slice = @($Frames | Where-Object { [long]$_.utc_ms -ge $low -and [long]$_.utc_ms -lt $low+2000 })
        $period = if ($side -eq -1) { 'Before' } else { 'After' }
        Get-MeshInterval $slice "$($e.Event) $($e.UTC) $period"
    }
}
if ($near) { $near | Export-Csv "$Dir/marker-workload.csv" -NoTypeInformation }
# CPU phases overlap each other and the GPU. Use adjacent cumulative samples
# inside this segment and normalize to the matching native present count.
$index = @{}
foreach ($row in $Frames) { $index[[string]$row.elapsed_us] = [long]$row.native_present_ok_total }
$bounds = @{}
foreach ($r in $Cpu) {
    if (!$index.ContainsKey([string]$r.elapsed_us)) { continue }
    if (!$bounds.ContainsKey($r.phase)) { $bounds[$r.phase] = @($r,$r) }
    $bounds[$r.phase][1] = $r
}
$cpuRows = foreach ($phase in $bounds.Keys) {
    $a,$b = $bounds[$phase]
    $span = $index[$b.elapsed_us] - $index[$a.elapsed_us]
    if ($span -le 0) { continue }
    $ns = [long]$b.total_ns - [long]$a.total_ns
    $calls = [long]$b.total_calls - [long]$a.total_calls
    if ($ns -lt 0 -or $calls -lt 0) { continue }
    [pscustomobject]@{Phase=$phase; Presents=$span; CpuMsPerFrame=[math]::Round($ns/1e6/$span,5)
        CallsPerFrame=[math]::Round($calls/$span,3); MeanUsPerCall=$(if ($calls) { [math]::Round($ns/1000/$calls,3) })}
}
if ($cpuRows) { $cpuRows | Sort-Object CpuMsPerFrame -Descending | Export-Csv "$Dir/cpu-phases.csv" -NoTypeInformation }
