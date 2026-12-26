param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test28 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'geometry-24'
$segment='Manual01-14999'
[void][IO.Directory]::CreateDirectory("$folder\$segment")
$summary="$folder\test28-resources.csv"
$shortlist="$folder\test28-static.csv"
$runner="$PSScriptRoot\Geometry.ps1"
$profile="$folder\active-profile.txt"
@('Generation=28','CaptureMode=Diagnostic','ProfileGpu=True','LayoutsEnabled=True','LocalReuseRequested=True') | Set-Content $profile
$sample=[ordered]@{ Segment=$segment; Presents=100; WindowsSeen=10; WindowsUsed=10 }
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 28 |
    Where-Object { $_ -match '^((assets|gather|pipeline|memory|render|mesh)21_|(compute|mesh|assets|pipeline|memory)22_|pipeline20_|render20_dispatches)' })
if (@($keys | Where-Object { $_ -match '22_' }).Count -ne 32) { throw 'Wrong Test 28 fixture schema' }
foreach ($key in $keys) { $sample[$key]=0 }
$sample.mesh22_arena_indirect=50; $sample.mesh22_arena_direct=30; $sample.mesh22_private_indexed=20
$sample.mesh22_index_binds=40; $sample.mesh22_index_elided=60
$sample.assets22_inputs_stable=34; $sample.assets22_ranges_partial=80
$sample.assets22_hot_direct=2; $sample.assets22_hot_indirect=7
$sample.compute22_read_plans=30; $sample.compute22_read_elided=24
$sample.compute22_table_binds=100; $sample.compute22_host_overflow=8; $sample.compute22_selected_overflow=2
$sample.pipeline22_compute_ready=9; $sample.pipeline22_compute_miss=1
$sample.memory22_capacity_delta=5MB
$sample.assets21_direct=70; $sample.assets21_indirect=30
$sample.assets21_prior_direct=50; $sample.assets21_prior_indirect=10
$sample.assets21_table_churn=25; $sample.assets21_recent_table=5
$sample.assets21_repeat_direct=12; $sample.assets21_repeat_indirect=3
$sample.assets21_repeat_bytes=50MB; $sample.assets21_incomplete=100
$sample.pipeline21_shadow_ready=15; $sample.pipeline21_shadow_miss=5
$sample.pipeline21_other_ready=0; $sample.pipeline21_other_miss=5
$sample.memory21_samples=20; $sample.memory21_denied=4
$sample.render20_dispatches=100; $sample.render21_dispatches=65; $sample.mesh21_prep_packs=501
$full=[ordered]@{ native_present_ok_total=200 }
foreach ($key in $keys) { $full[$key+'_total']=$sample[$key] }
$full.pipeline22_compute_ready_total=1; $full.pipeline22_compute_miss_total=3
$full.pipeline20_hits_total=80; $full.pipeline20_misses_total=20
$full.pipeline21_history_ready_total=1; $full.pipeline21_history_miss_total=0
[pscustomobject]$full | Export-Csv "$folder\probe-totals.csv" -NoTypeInformation
[pscustomobject]$sample | Export-Csv "$folder\test28-draws.csv" -NoTypeInformation
@('Segment,Status,BenchmarkEligible',"$segment,Complete,True") | Set-Content "$folder\test28-capture.csv"
@('Stage,TimingStatus,MsPerFrame','"mesh raster: [mesh 0a2ea81ca59d6510, pixel 19acd330dacc8f32]",OK,1.2345',
    '"mesh compute: [mesh 0a2ea81ca59d6510, pixel 19acd330dacc8f32]",Incomplete,99') |
    Set-Content "$folder\$segment\mesh-pipelines.csv"
$prefix='Patrick Assets21 mesh=0a2ea81ca59d6510 pixel=19acd330dacc8f32'
@("$prefix first=1 last=64 direct=20 indirect=10 output_bytes=512 repeat=4 churn=2 incomplete=30",
    "$prefix first=65 last=128 direct=4 indirect=4 output_bytes=1024 repeat=2 churn=0 incomplete=8",
    "$prefix first=129 last=192 direct=0 indirect=1 output_bytes=0 repeat=7 churn=0 incomplete=1",
    'truncated') | Set-Content "$folder\patrick-static21.txt"
& $runner -Output $folder
$parts=@(Import-Csv $summary)
if ($parts.Count -ne 2 -or $parts[0].Scope -ne 'Session' -or $parts[0].ValidatorHitPct -ne '80' -or
    $parts[0].HistoryFirstReadyPct -ne '100' -or $parts[1].HistoryFirstReadyPct -or $parts[1].ValidatorHitPct -or
    $parts[0].ComputeFirstReadyPct -ne '25' -or $parts[1].ComputeFirstReadyPct -ne '90' -or
    $parts[1].IndexStatus -ne 'Balanced' -or $parts[1].IndexedDraws -ne '100' -or
    $parts[1].IndexBindsElidedPct -ne '60' -or $parts[1].ArenaIndexPct -ne '80' -or
    $parts[1].DescriptorDemandOverHostPct -ne '8' -or $parts[1].DescriptorPicksOverHostPct -ne '2' -or
    $parts[1].ReadPlanElidedPct -ne '80' -or $parts[1].RequestedCapacityDeltaMiB -ne '5' -or
    $parts[1].StableInputsIgnoringTablesPct -ne '34' -or $parts[1].PartialRootRangePct -ne '80' -or
    $parts[1].Status -ne 'Observed' -or $parts[1].ShadowFirstReadyPct -ne '75' -or
    $parts[1].OtherFirstReadyPct -ne '0' -or $parts[1].UploadSampleDeniedPct -ne '20' -or
    $parts[1].WideResolvePct -ne '65' -or $parts[1].mesh21_prep_packs -ne '501' -or
    $parts[1].TripleObservationPct -ne '15' -or $parts[1].IncompleteInputsPct -ne '100' -or
    $parts[1].RecentTableAmongChangedPct -ne '20' -or [double]$parts[1].RepeatDirectOutputMiBPerPresent -ne 0.5) {
    throw 'Session and manual probe accounting failed.'
}
$rows=@(Import-Csv $shortlist)
if ($rows.Count -ne 1 -or $rows[0].GeometryReplay -ne 'Requested. See static counters' -or $parts[1].GeometryReplay -ne $rows[0].GeometryReplay -or $rows[0].Repeats -ne '6' -or
    $rows[0].DirectOutputBytes -ne '1536' -or $rows[0].Incomplete -ne '38' -or $rows[0].RejectedRows -ne '2' -or
    $rows[0].TimingCoverage -ne 'Raster only' -or $rows[0].ManualPairTotalMs -or
    $rows[0].ManualPairRasterMs -ne '1.2345' -or $rows[0].ManualPairComputeMs) {
    throw 'Bounded catalogue aggregation or GPU join failed.'
}
# The most expensive Test 21 pair was absent from the byte-ranked catalogue.
# It must now win over recorded byte counts, with missing counters left blank.
$timing="$folder\$segment\mesh-pipelines.csv"
@('"mesh compute: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",OK,0.43524',
    '"mesh raster: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",OK,1.67073',
    '"mesh raster: [mesh 0000000000000011, pixel 0000000000000012]",OK,2',
    '"mesh compute: [mesh 0000000000000001, pixel 0000000000000002]",OK,10',
    '"mesh compute: [mesh 0000000000000001, pixel 0000000000000002]",OK,12') | Add-Content $timing
& $runner -Output $folder
$ranked=@(Import-Csv $shortlist)
if ($ranked.Count -ne 4 -or $ranked[0].Mesh -ne '45f081396c2c59ba' -or
    $ranked[0].TimingCoverage -ne 'Complete' -or [double]$ranked[0].ManualPairTotalMs -ne 2.10597 -or
    $ranked[0].Records -or $ranked[0].DirectOutputBytes -or $ranked[0].Scope -ne 'Manual timing only' -or
    $ranked[1].MeasuredStageMs -ne '2' -or $ranked[1].ManualPairTotalMs -or
    $ranked[2].DirectOutputBytes -ne '1536' -or $ranked[3].TimingCoverage -ne 'Missing' -or
    $ranked[3].ManualPairComputeMs -or $ranked[3].TimingSegment) { throw 'GPU timing rank or duplicate guard failed.' }
$catalogue="$folder\patrick-static21.txt"
$original=Get-Content $catalogue
Remove-Item -LiteralPath $catalogue
& $runner -Output $folder
if (@(Import-Csv $shortlist)[0].Mesh -ne '45f081396c2c59ba') { throw 'Lost timing-only pairs without a catalogue.' }
$original | Set-Content $catalogue
@('Segment,Status,BenchmarkEligible',"$segment,Partial manual,False") | Set-Content "$folder\test28-capture.csv"
$sample.assets21_repeat_direct=72
$sample.memory21_denied=25
$sample.mesh22_index_binds=41
$sample.compute22_selected_overflow=105
[pscustomobject]$sample | Export-Csv "$folder\test28-draws.csv" -NoTypeInformation
& $runner -Output $folder
$part=@(Import-Csv $summary)[1]
if ($part.IndexStatus -ne 'Check index totals' -or $part.IndexBindsElidedPct -or $part.IndexedDraws -or
    $part.DescriptorPicksOverHostPct -or $part.StableInputsIgnoringTablesPct -or
    $part.TripleObservationPct -or $part.UploadSampleDeniedPct -or (Import-Csv $shortlist).TimingSegment) {
    throw 'Incomplete capture or inconsistent counts were scored.'
}
$sample.Remove('assets21_repeat_direct')
$sample.Remove('pipeline21_shadow_miss')
$sample.Remove('pipeline22_compute_miss')
$sample.Remove('mesh22_arena_direct')
[pscustomobject]$sample | Export-Csv "$folder\test28-draws.csv" -NoTypeInformation
Remove-Item -LiteralPath "$folder\probe-totals.csv"
& $runner -Output $folder
$parts=@(Import-Csv $summary)
if ($parts[0].Status -ne 'Missing session totals' -or $parts[0].ValidatorHitPct -or
    $parts[1].IndexStatus -ne 'Missing index counters' -or $parts[1].IndexBindsElidedPct -or
    $parts[1].ComputeFirstReadyPct -or $parts[1].StableInputsIgnoringTablesPct -or
    $parts[1].SurveyStatus -ne 'Missing survey counters' -or $parts[1].ShadowFirstReadyPct) {
    throw 'Missing resource data became a measured result.'
}
$sample['mesh22_arena_direct']=30; $sample.mesh22_index_binds=40
[pscustomobject]$sample | Export-Csv "$folder\test28-draws.csv" -NoTypeInformation
@('Segment,Status,BenchmarkEligible',"$segment,Complete,True") | Set-Content "$folder\test28-capture.csv"
@('Generation=28','CaptureMode=Clean','ProfileGpu=False','LayoutsEnabled=False','LocalReuseRequested=False') | Set-Content $profile
& $runner -Output $folder
$part=@(Import-Csv $summary)[1]
if ($part.SurveyStatus -ne 'GPU profiling off' -or $part.TripleObservationPct -or $part.assets21_direct -or
    $part.assets22_hot_direct -or $part.compute22_read_plans -or $part.ReadPlanElidedPct -or
    $part.IndexBindsElidedPct -ne '60' -or $part.memory22_capacity_delta -ne '5242880' -or
    $part.GeometryReplay -ne 'Off' -or $part.Layouts -ne 'Disabled' -or $part.mesh21_prep_packs -ne '501' -or (Import-Csv $shortlist).Mesh) {
    throw 'Clean comparison inherited geometry evidence or lost CPU counters.'
}
Write-Host 'Test 28 verified partial runs, missing probes, bounded candidate ranking, shader-pair timing and startup totals.'
