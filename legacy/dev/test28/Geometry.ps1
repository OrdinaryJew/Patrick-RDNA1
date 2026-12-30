# Keep cumulative startup events separate from manual-window deltas. Work only
# from existing small summaries and the bounded per-thread catalogue.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '28') { return }
$profiled=$meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -ne 'Clean'
$assetMode=if ($meta.LayoutsEnabled -eq 'True') { 'Enabled' } elseif ($meta.LayoutsEnabled -eq 'False') { 'Disabled' } else { 'Unknown' }

$replayMode=if ($meta.LocalReuseRequested -eq 'True') { 'Requested. See static counters' }
    elseif ($meta.LocalReuseRequested -eq 'False') { 'Off' } else { 'Unknown' }

function Read-Summary21([string]$Path,[long]$Limit) {
    if ((Test-Path -LiteralPath $Path -PathType Leaf) -and (Get-Item -LiteralPath $Path).Length -le $Limit) {
        Import-Csv -LiteralPath $Path
    }
}
function Rate21($n,$d) {
    if ($null -ne $n -and $null -ne $d -and $d -gt 0 -and $n -le $d) { [math]::Round(100.0*$n/$d,4) }
}
function Hit21($ready,$miss) {
    if ($null -ne $ready -and $null -ne $miss) { Rate21 $ready ($ready+$miss) }
}

$totals=@(Read-Summary21 "$Output\probe-totals.csv" 1MB)
$manual=@(Read-Summary21 "$Output\test28-draws.csv" 1MB | Where-Object Segment -Match '^Manual\d+-\d+$')
$captures=@(Read-Summary21 "$Output\test28-capture.csv" 256KB)
$fields=@(
    'pipeline20_hits','pipeline20_misses','pipeline20_cached','pipeline20_skipped',
    'pipeline21_shadow_ready','pipeline21_shadow_miss','pipeline21_other_ready','pipeline21_other_miss',
    'pipeline21_history_ready','pipeline21_history_miss','memory21_samples','memory21_denied',
    'render20_dispatches','render21_ready','render21_fallback','render21_dispatches',
    'render21_halo_saved','render21_probe_saved','mesh21_prep_packs',
    'gather21_absent','gather21_rejected','gather21_mip',
    'assets21_direct','assets21_indirect','assets21_prior_direct','assets21_prior_indirect',
    'assets21_changed_constants','assets21_changed_arguments','assets21_table_churn',
    'assets21_recent_table','assets21_repeat_direct','assets21_repeat_indirect',
    'assets21_repeat_bytes','assets21_busy','assets21_incomplete','assets21_conflicts','assets21_published'
)
$native22=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 28 |
    Where-Object { $_ -match '^(compute|mesh|assets|pipeline|memory)22_' })
if ($native22.Count -ne 32) { throw 'Test 28 resource counters do not match the native schema.' }
$fields+=$native22

$resources=for ($index=-1; $index -lt $manual.Count; $index++) {
    $session=$index -eq -1
    $sample=if ($session) { if ($totals.Count -eq 1) { $totals[0] } } else { $manual[$index] }
    $suffix=if ($session) { '_total' } else { '' }
    $presents=if ($session) { $sample.native_present_ok_total } else { $sample.Presents }
    $active=$session -or $sample.WindowsUsed -match '^[1-9]\d*$'
    $values=@{}
    $missing=0
    $unknown=0
    foreach ($field in $fields) {
        $survey=$field -match '^assets(21|22)_'
        $values[$field]=$null
        if (!$profiled -and ($survey -or $field -match '^(gather21|compute22)_')) { continue }
        $v=if ($sample) { $sample.($field+$suffix) }
        if ($active -and $v -match '^\d{1,16}$') { $values[$field]=[long]$v }
        elseif ($survey) { $unknown++ }
        else { $missing++ }
    }
    $v=$values
    $seen=$v.assets21_direct+$v.assets21_indirect
    $prior=$v.assets21_prior_direct+$v.assets21_prior_indirect
    $repeat=$v.assets21_repeat_direct+$v.assets21_repeat_indirect
    $consistent=$profiled -and !$unknown -and $seen -gt 0 -and
        $v.assets21_prior_direct -le $v.assets21_direct -and $v.assets21_prior_indirect -le $v.assets21_indirect -and
        $v.assets21_repeat_direct -le $v.assets21_prior_direct -and $v.assets21_repeat_indirect -le $v.assets21_prior_indirect -and
        $v.assets21_recent_table -le $v.assets21_table_churn -and $v.assets21_table_churn -le $prior -and
        $v.assets21_busy -le $seen -and $v.assets21_incomplete -le $seen
    # Domains differ. Seen counts sources with root views only. Missing
    # tables, missing constants and watched pairs can also include draws with
    # no root views. Only form ratios with the correct population.
    $stableOK=$consistent -and $v.assets22_inputs_stable -ge $repeat -and $v.assets22_inputs_stable -le $prior
    $hasIndices=$null -ne $v.mesh22_arena_indirect -and $null -ne $v.mesh22_arena_direct -and
        $null -ne $v.mesh22_private_indexed -and $null -ne $v.mesh22_index_binds -and $null -ne $v.mesh22_index_elided
    $indexed=$v.mesh22_arena_indirect+$v.mesh22_arena_direct+$v.mesh22_private_indexed
    $balanced=$hasIndices -and $indexed -eq ($v.mesh22_index_binds+$v.mesh22_index_elided)
    $receipt=@($captures | Where-Object { $_.Segment -eq $sample.Segment })
    $row=[ordered]@{
        Scope=if ($session) { 'Session' } else { 'Manual' }
        CaptureStatus=$(if (!$session -and $receipt.Count -eq 1) { $receipt[0].Status })
        Segment=if ($session) { 'All recorded activity' } else { $sample.Segment }
        Mode=$meta.CaptureMode; Layouts=$assetMode; GeometryReplay=$replayMode
        Status=if (!$sample) { 'Missing session totals' } elseif (!$active) { 'No qualifying windows' }
            elseif ($missing) { 'Missing resource counters' }
            elseif (!$session -and $sample.WindowsSeen -ne $sample.WindowsUsed) { 'Partial windows' }
            else { 'Observed' }
        Presents=$(if ($presents -match '^\d{1,16}$') { [long]$presents })
        ValidatorHitPct=Hit21 $v.pipeline20_hits $v.pipeline20_misses
        ShadowFirstReadyPct=Hit21 $v.pipeline21_shadow_ready $v.pipeline21_shadow_miss
        OtherFirstReadyPct=Hit21 $v.pipeline21_other_ready $v.pipeline21_other_miss
        HistoryFirstReadyPct=Hit21 $v.pipeline21_history_ready $v.pipeline21_history_miss
        ComputeFirstReadyPct=Hit21 $v.pipeline22_compute_ready $v.pipeline22_compute_miss
        IndexStatus=if (!$hasIndices) { 'Missing index counters' } elseif (!$balanced) { 'Check index totals' }
            elseif (!$indexed) { 'No indexed draws' } else { 'Balanced' }
        IndexedDraws=$(if ($balanced) { $indexed })
        IndexBindsElidedPct=$(if ($balanced) { Rate21 $v.mesh22_index_elided $indexed })
        ArenaIndexPct=$(if ($balanced) { Rate21 ($v.mesh22_arena_indirect+$v.mesh22_arena_direct) $indexed })
        # Demand can exceed direct capacity even if the list path succeeds.
        DescriptorDemandOverHostPct=Rate21 $v.compute22_host_overflow $v.compute22_table_binds
        DescriptorPicksOverHostPct=Rate21 $v.compute22_selected_overflow $v.compute22_table_binds
        ReadPlanElidedPct=Rate21 $v.compute22_read_elided $v.compute22_read_plans
        # Cumulative reductions in reservation requests, independent of peak residency.
        RequestedCapacityDeltaMiB=$(if ($null -ne $v.memory22_capacity_delta) {
            [math]::Round($v.memory22_capacity_delta/1MB,5)
        })
        UploadSampleDeniedPct=Rate21 $v.memory21_denied $v.memory21_samples
        WideResolvePct=Rate21 $v.render21_dispatches $v.render20_dispatches
        SurveyStatus=if (!$profiled) { 'GPU profiling off' } elseif ($unknown) { 'Missing survey counters' }
            elseif (!$seen) { 'No surveyed sources' } elseif (!$stableOK) { 'Check survey totals' }
            else { 'Binding evidence only' }
        PriorSourcePct=$(if ($consistent) { Rate21 $prior $seen })
        RecentTableAmongChangedPct=$(if ($consistent) { Rate21 $v.assets21_recent_table $v.assets21_table_churn })
        TripleObservationPct=$(if ($consistent) { Rate21 $repeat $seen })
        # Three observations with matching root ranges, constants and argument
        # locations. Table handles may rotate. Never use this to enable replay.
        StableInputsIgnoringTablesPct=$(if ($stableOK) { Rate21 $v.assets22_inputs_stable $seen })
        PartialRootRangePct=$(if ($consistent) { Rate21 $v.assets22_ranges_partial $seen })
        IncompleteInputsPct=$(if ($consistent) { Rate21 $v.assets21_incomplete $seen })
        RepeatDirectOutputMiBPerPresent=$(if ($consistent -and $presents -match '^[1-9]\d{0,15}$') {
            [math]::Round($v.assets21_repeat_bytes/1MB/[long]$presents,5)
        })
    }
    foreach ($key in $fields) { $row[$key]=$values[$key] }
    [pscustomobject]$row
}
$resources | Export-Csv -LiteralPath "$Output\test28-resources.csv" -NoTypeInformation -Encoding UTF8

# The survey exports at most 4 entries per worker per 64 presents and up to
# 4096 rows for the session. These are observations, never object counts or
# immutable inputs. A damaged/truncated row cannot become a candidate.
$file="$Output\patrick-static21.txt"
$pairs=@{}
$read=0; $skipped=0
$pattern='^Patrick Assets21 mesh=([0-9a-f]{16}) pixel=([0-9a-f]{16}) first=(\d{1,12}) last=(\d{1,12}) direct=(\d{1,12}) indirect=(\d{1,12}) output_bytes=(\d{1,15}) repeat=(\d{1,12}) churn=(\d{1,12}) incomplete=(\d{1,12})$'
if ($profiled -and (Test-Path -LiteralPath $file -PathType Leaf)) {
    if ((Get-Item -LiteralPath $file).Length -le 2MB) {
        foreach ($line in [IO.File]::ReadLines($file)) {
            if (++$read -gt 4096) { $skipped++; break }
            if ($line -cnotmatch $pattern) { $skipped++; continue }
            $id=$Matches[1]+'-'+$Matches[2]
            $direct=[long]$Matches[5]; $indirect=[long]$Matches[6]; $bytes=[long]$Matches[7]
            $repeat=[long]$Matches[8]; $churn=[long]$Matches[9]; $incomplete=[long]$Matches[10]
            $n=$direct+$indirect
            if (!$n -or (!$direct -and $bytes) -or [long]$Matches[3] -gt [long]$Matches[4] -or
                $repeat -gt $n -or $churn -gt $n -or $incomplete -gt $n) { $skipped++; continue }
            if (!$pairs.ContainsKey($id)) {
                $pairs[$id]=[pscustomobject]@{ Mesh=$Matches[1]; Pixel=$Matches[2]; Records=0; Direct=0L; Indirect=0L
                    DirectOutputBytes=0L; Repeats=0L; ChangedTable=0L; Incomplete=0L }
            }
            $p=$pairs[$id]; $p.Records++; $p.Direct+=$direct; $p.Indirect+=$indirect
            $p.DirectOutputBytes+=$bytes; $p.Repeats+=$repeat; $p.ChangedTable+=$churn; $p.Incomplete+=$incomplete
        }
    } else { $skipped++ }
}

# Only join the single unambiguous manual drive. GPU times cover the entire
# shader pair in that segment, including work outside shortlisted inputs.
$timing=@{}
if ($profiled -and $manual.Count -eq 1 -and $captures.Count -eq 1 -and
    $captures[0].BenchmarkEligible -eq 'True' -and $captures[0].Segment -eq $manual[0].Segment -and
    $manual[0].WindowsUsed -match '^[1-9]\d*$' -and
    $manual[0].WindowsUsed -eq $manual[0].WindowsSeen) {
    $segment=$manual[0].Segment
    foreach ($item in (Read-Summary21 "$Output\$segment\mesh-pipelines.csv" 128KB)) {
        if ($item.TimingStatus -ne 'OK' -or $item.MsPerFrame -notmatch '^\d{1,6}(\.\d{1,12})?$' -or
            $item.Stage -cnotmatch '^mesh (compute|raster): \[mesh ([0-9a-f]{16}), pixel ([0-9a-f]{16})\]$') { continue }
        $id=$Matches[2]+'-'+$Matches[3]
        $key=$id+'-'+$Matches[1]
        # Timing-only rows have unknown recurrence counts. Never turn a
        # missing catalogue observation into a zero or a static candidate.
        if (!$pairs.ContainsKey($id)) {
            $pairs[$id]=[pscustomobject]@{ Mesh=$Matches[2]; Pixel=$Matches[3] }
        }
        if ($timing.ContainsKey($key)) { $timing[$key]=$null }
        else { $timing[$key]=$item.MsPerFrame }
    }
}
# Rank the union by measured cost, even when the byte survey omitted
# an expensive pair. A single available stage is a lower bound only. Ties
# prefer complete pairs, then the existing catalogue evidence and IDs.
$shortlist=@($pairs.Values)
if (!$shortlist.Count) { $shortlist=@([pscustomobject]@{}) }
$result=foreach ($pair in $shortlist) {
    $id=[string]$pair.Mesh+'-'+$pair.Pixel
    $cs=$timing[$id+'-compute']; $rs=$timing[$id+'-raster']
    $both=$null -ne $cs -and $null -ne $rs
    $measured=$null -ne $cs -or $null -ne $rs
    $cost=if ($measured) { [math]::Round(([double]$cs+[double]$rs),12) }
    [pscustomobject][ordered]@{
        Scope=if ($pair.Mesh -and !$pair.Records) { 'Manual timing only' } else { 'Session shortlist' }
        Mode=$meta.CaptureMode; Layouts=$assetMode; GeometryReplay=$replayMode
        Status=if (!$profiled) { 'GPU profiling off' } elseif (!$pair.Mesh -and $skipped) { 'Invalid catalogue' }
            elseif (!$pair.Mesh) { 'No catalogue rows' } elseif (!$pair.Records) { 'No binding sample' }
            else { 'Binding evidence only' }
        Mesh=$pair.Mesh; Pixel=$pair.Pixel; Records=$pair.Records; Direct=$pair.Direct; Indirect=$pair.Indirect
        DirectOutputBytes=$pair.DirectOutputBytes; Repeats=$pair.Repeats; ChangedTable=$pair.ChangedTable
        Incomplete=$pair.Incomplete; RejectedRows=$skipped
        TimingSegment=$(if ($measured) { $segment })
        TimingCoverage=if ($both) { 'Complete' } elseif ($null -ne $cs) { 'Compute only' }
            elseif ($null -ne $rs) { 'Raster only' } else { 'Missing' }
        ManualPairComputeMs=$cs; ManualPairRasterMs=$rs
        ManualPairTotalMs=$(if ($both) { $cost })
        MeasuredStageMs=$cost
    }
}
$result | Sort-Object MeasuredStageMs,ManualPairTotalMs,Repeats,DirectOutputBytes,Indirect,Mesh,Pixel -Descending |
    Select-Object -First 64 | Export-Csv -LiteralPath "$Output\test28-static.csv" -NoTypeInformation -Encoding UTF8
