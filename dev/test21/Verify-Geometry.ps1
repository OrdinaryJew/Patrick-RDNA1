param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test21 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'geometry-21'
$segment='Manual01-14999'
[void][IO.Directory]::CreateDirectory("$folder\$segment")
$summary="$folder\test21-resources.csv"
$shortlist="$folder\test21-static.csv"
$runner="$PSScriptRoot\Geometry.ps1"
$profile="$folder\active-profile.txt"
@('Generation=21','CaptureMode=Diagnostic','ProfileGpu=True','LayoutsEnabled=True') | Set-Content $profile
$sample=[ordered]@{ Segment=$segment; Presents=100; WindowsSeen=10; WindowsUsed=10 }
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 21 |
    Where-Object { $_ -match '^((assets|gather|pipeline|memory|render|mesh)21_|pipeline20_|render20_dispatches)' })
foreach ($key in $keys) { $sample[$key]=0 }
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
$full.pipeline20_hits_total=80; $full.pipeline20_misses_total=20
$full.pipeline21_history_ready_total=1; $full.pipeline21_history_miss_total=0
[pscustomobject]$full | Export-Csv "$folder\probe-totals.csv" -NoTypeInformation
[pscustomobject]$sample | Export-Csv "$folder\test21-draws.csv" -NoTypeInformation
@('Segment,Status,BenchmarkEligible',"$segment,Complete,True") | Set-Content "$folder\test21-capture.csv"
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
    $parts[1].Status -ne 'Observed' -or $parts[1].ShadowFirstReadyPct -ne '75' -or
    $parts[1].OtherFirstReadyPct -ne '0' -or $parts[1].UploadSampleDeniedPct -ne '20' -or
    $parts[1].WideResolvePct -ne '65' -or $parts[1].mesh21_prep_packs -ne '501' -or
    $parts[1].TripleObservationPct -ne '15' -or $parts[1].IncompleteInputsPct -ne '100' -or
    $parts[1].RecentTableAmongChangedPct -ne '20' -or [double]$parts[1].RepeatDirectOutputMiBPerPresent -ne 0.5) {
    throw 'Session and manual probe accounting failed.'
}
$rows=@(Import-Csv $shortlist)
if ($rows.Count -ne 1 -or $rows[0].GeometryReplay -ne 'Off' -or $rows[0].Repeats -ne '6' -or
    $rows[0].DirectOutputBytes -ne '1536' -or $rows[0].Incomplete -ne '38' -or $rows[0].RejectedRows -ne '2' -or
    $rows[0].ManualPairRasterMs -ne '1.2345' -or $rows[0].ManualPairComputeMs) {
    throw 'Bounded catalogue aggregation or GPU join failed.'
}
@('Segment,Status,BenchmarkEligible',"$segment,Partial manual,False") | Set-Content "$folder\test21-capture.csv"
$sample.assets21_repeat_direct=72
$sample.memory21_denied=25
[pscustomobject]$sample | Export-Csv "$folder\test21-draws.csv" -NoTypeInformation
& $runner -Output $folder
$part=@(Import-Csv $summary)[1]
if ($part.TripleObservationPct -or $part.UploadSampleDeniedPct -or (Import-Csv $shortlist).TimingSegment) {
    throw 'Incomplete capture or inconsistent counts were scored.'
}
$sample.Remove('assets21_repeat_direct')
$sample.Remove('pipeline21_shadow_miss')
[pscustomobject]$sample | Export-Csv "$folder\test21-draws.csv" -NoTypeInformation
Remove-Item -LiteralPath "$folder\probe-totals.csv"
& $runner -Output $folder
$parts=@(Import-Csv $summary)
if ($parts[0].Status -ne 'Missing session totals' -or $parts[0].ValidatorHitPct -or
    $parts[1].SurveyStatus -ne 'Missing survey counters' -or $parts[1].ShadowFirstReadyPct) {
    throw 'Missing resource data became a measured result.'
}
@('Generation=21','CaptureMode=Clean','ProfileGpu=False','LayoutsEnabled=False') | Set-Content $profile
& $runner -Output $folder
$part=@(Import-Csv $summary)[1]
if ($part.SurveyStatus -ne 'GPU profiling off' -or $part.TripleObservationPct -or $part.assets21_direct -or
    $part.Layouts -ne 'Disabled' -or $part.mesh21_prep_packs -ne '501' -or (Import-Csv $shortlist).Mesh) {
    throw 'Clean comparison inherited geometry evidence or lost CPU counters.'
}
Write-Host 'Test 21 verified partial runs, missing probes, bounded candidate ranking, shader-pair timing and startup totals.'
