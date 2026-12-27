param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test34 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'batches33'
$id='Manual01-110'
$sub=Join-Path $folder $id
[void][IO.Directory]::CreateDirectory($sub)
$dest=Join-Path $folder 'test34-batches.csv'
$run=Join-Path $PSScriptRoot 'Batches.ps1'
$active=Join-Path $folder 'active-profile.txt'
$windowsFile=Join-Path $sub 'bottleneck-windows.csv'
$totalsFile=Join-Path $folder 'probe-totals.csv'
$receipts=Join-Path $folder 'test34-capture.csv'
@('Generation=34','CaptureMode=Diagnostic','ProfileGpu=True','DirectVertexRequested=True','IndirectTrialRequested=True') | Set-Content -LiteralPath $active
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content -LiteralPath $receipts

$values=[ordered]@{
    candidates=100; unsafe=2; observe=3; resolve_failed=1; prepared=94
    fallback=4; recorded=90; sampled=9; bypass=2; empty=3; multi=3; invalid=1; conflict=0
}
$newValues=[ordered]@{
    mixed_batches=5; mixed_records=28; mixed_trials=10; sparse_batches=2; sparse_trials=3
    reject_layout=1; reject_source=1; reject_shared=0; reject_program=0; reject_plan=2
    snapshot_hits=91; snapshot_misses=4; recovered_sampled=5; recovered_bypass=1
    recovered_conflict=0; recovered_multi=2
}
$policy=[ordered]@{
    direct_considered=89; direct_unbatched=5; direct_defer_failed=1; direct_ordered=75; direct_limited=6; direct_control=2
    trial_considered=205; trial_deferred=101; trial_selected=100; trial_control=4
    corner_deltas=35; corner_constants_saved=94; corner_views_saved=31; corner_static_saved=105
    route_rows=29; route_dropped=0
}
$totals=[ordered]@{indirect32_pipelines_total=5; render27_draws_total=150; render31_immediate_total=0}
foreach ($name in $policy.Keys) { $totals["render34_${name}_total"]=2*$policy[$name] }
foreach ($name in $newValues.Keys) { $totals["indirect33_${name}_total"]=2*$newValues[$name] }
foreach ($name in $values.Keys) { $totals["indirect32_${name}_total"]=2*$values[$name] }
[pscustomobject]$totals | Export-Csv -LiteralPath $totalsFile -NoTypeInformation
$rows=@(0..17 | ForEach-Object {
    $w=[ordered]@{StartSecond=$_*10;Complete='True';native_present_ok_delta=93}
    foreach ($name in $values.Keys) { $w["indirect32_${name}_delta"]=if ($_ -eq 0) { $values[$name] } else { 0 } }
    foreach ($name in $newValues.Keys) { $w["indirect33_${name}_delta"]=if ($_ -eq 0) { $newValues[$name] } else { 0 } }
    $w.render27_draws_delta=if ($_ -eq 0) { 75 } else { 0 }
    $w.render31_immediate_delta=0
    foreach ($name in $policy.Keys) { $w["render34_${name}_delta"]=if ($_ -eq 0) { $policy[$name] } else { 0 } }
    [pscustomobject]$w
})
function Read-PatrickBatchFixture33 {
    $rows | Export-Csv -LiteralPath $windowsFile -NoTypeInformation
    & $run -Output $folder
    if ([IO.File]::Exists($dest)) { Import-Csv -LiteralPath $dest }
}
$all=@(Read-PatrickBatchFixture33)
$d=$all[1]
if ($all.Count -ne 2 -or $all[0].Scope -ne 'Session' -or $all[0].SessionPipelines -ne '5' -or
    $all[0].SingleGroupSamples -ne '4' -or $d.SessionPipelines -or $d.Scope -ne 'Drive' -or $d.Segment -ne $id -or
    $d.Seconds -ne '180' -or $d.ConditionalCommandsRecorded -ne '90' -or $d.RetiredArgumentSamples -ne '9' -or
    $d.SingleGroupSamples -ne '2' -or $d.PreservedForDiscovery -ne '3' -or $d.OversizeSamples -ne '1' -or
    $d.SampleResidual -ne '0' -or $d.ResolveResidual -ne '0' -or $d.RecordResidual -ne '0' -or
    $d.WitnessStatus -ne 'Single-group substitution observed') { throw 'Recorded commands, valid samples or session counts were conflated.' }
if ($d.RecoveredTrials -ne '13' -or $d.MixedTrials -ne '10' -or $d.SparseOnlyTrials -ne '3' -or
    $d.RecoveredArgumentSamples -ne '5' -or $d.RecoveredSingleGroupSamples -ne '1' -or
    $d.RecoveredEmptyOrOversize -ne '2' -or $d.RecoveredSingleGroupSamplePct -ne '20' -or
    $d.SampleCountsBalanced -ne 'True' -or $d.CommandCountsBalanced -ne 'True' -or
    $d.FallbackResidual -ne '0' -or $d.SnapshotResidual -ne '0' -or $d.RejectPlan -ne '2' -or
    $all[0].RecoveredSingleGroupSamples -ne '2') { throw 'Missing or duplicated recovered trials.' }
if ($d.TrialPolicyBalanced -ne 'True' -or $d.DirectPolicyBalanced -ne 'True' -or $d.TrialSelected -ne '100' -or
    $d.TrialDeferred -ne '101' -or $d.DirectRecorded -ne '75' -or $d.StaticSetsSaved -ne '105' -or $d.DirectOffVerified) {
    throw 'Admission, refusal and accepted commands must retain distinct scopes.'
}
Remove-Item -LiteralPath $totalsFile
$routes="$folder\test34-routes.csv"
$routeFile="$folder\patrick-route34.txt"
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z','RequestedSeconds=180',
    'Marked=True','Scene=Manual01') | Set-Content -LiteralPath "$sub\capture-clock.txt"
$trace=@('UtcMs,Epoch,Mesh,Pixel,Trial,Class',
    '1767225599999,1,45f081396c2c59ba,59b1ba494f18c894,1,Multi',
    '1767225600000,2,45f081396c2c59ba,59b1ba494f18c894,1,Single',
    '1767225600001,2,45f081396c2c59ba,59b1ba494f18c894,1,Empty',
    '1767225600002,3,45f081396c2c59ba,59b1ba494f18c894,0,Single',
    '1767225600003,4,b7a81f5b96f4ca93,43e24028d4a1faef,0,Single',
    '1767225779999,5,b7a81f5b96f4ca93,43e24028d4a1faef,0,Conflict',
    '1767225780000,6,45f081396c2c59ba,59b1ba494f18c894,1,Multi')
$trace | Set-Content -LiteralPath $routeFile
[void](Read-PatrickBatchFixture33)
$class=@(Import-Csv -LiteralPath $routes)
if ($class.Count -ne 3 -or $class[1].Path -ne 'Conditional' -or $class[1].Epochs -ne '1' -or
    $class[1].Samples -ne '2' -or $class[1].VerifiedSubstitutions -ne '1' -or $class[1].SingleSamplePct -ne '50' -or
    $class[0].VerifiedSubstitutions -ne '0' -or $class[2].Shortlisted -ne 'False' -or $class[2].Conflicts -ne '1' -or
    $class[2].SingleSamplePct) { throw 'Conditional substitutions leaked into ordinary or out-of-window results.' }
'1767225600005,7,b7a81f5b96f4ca93,43e24028d4a1faef,1,Single' | Add-Content -LiteralPath $routeFile
[void](Read-PatrickBatchFixture33)
if (Test-Path -LiteralPath $routes) { throw 'Unexpected conditional shader accepted.' }
Remove-Item -LiteralPath $routeFile
$rows[0].render34_trial_selected_delta=99
$rows[0].render34_direct_considered_delta=88
$d=Read-PatrickBatchFixture33
if ($d.TrialPolicyBalanced -ne 'False' -or $d.DirectPolicyBalanced -ne 'False') { throw 'Inconsistent admissions accepted.' }
$rows[0].render34_trial_selected_delta=100
$rows[0].render34_direct_considered_delta=89
$rows[0].indirect33_recovered_bypass_delta=3
$d=Read-PatrickBatchFixture33
if ($d.WitnessStatus -ne 'Inconsistent recovered sample counts' -or $d.RecoveredSingleGroupSamplePct) {
    throw 'Recovered samples exceeded the whole sample pool.'
}
$rows[0].indirect33_recovered_bypass_delta=1
$rows[0].indirect33_mixed_trials_delta=91
$rows[0].indirect33_reject_source_delta=2
$rows[0].indirect33_snapshot_hits_delta=90
$d=Read-PatrickBatchFixture33
if ($d.CommandCountsBalanced -ne 'False' -or $d.OriginalPathPct -or $d.FallbackResidual -ne '-1' -or
    $d.SnapshotResidual -ne '1') { throw 'Cross-window command counts were silently reconciled.' }
$rows[0].indirect33_mixed_trials_delta=10
$rows[0].indirect33_reject_source_delta=1
$rows[0].indirect33_snapshot_hits_delta=91
$rows[0].indirect33_recovered_conflict_delta=1
$d=Read-PatrickBatchFixture33
if ($d.WitnessStatus -ne 'Conflicting GPU arguments' -or $d.RecoveredSingleGroupSamplePct) { throw 'A recovered conflict was ignored.' }
$rows[0].indirect33_recovered_conflict_delta=''
[void](Read-PatrickBatchFixture33)
if (Test-Path -LiteralPath $dest) { throw 'Missing recovery counter accepted as zero.' }
$rows[0].indirect33_recovered_conflict_delta=0
$rows[17].Complete='False'
$rows[17].indirect32_bypass_delta=999
$d=Read-PatrickBatchFixture33
if ($d.Seconds -ne '170' -or $d.SingleGroupSamples -ne '2' -or $d.Coverage -ne 'Partial') { throw 'Partial window counted.' }
$rows[0].indirect32_conflict_delta=1
$d=Read-PatrickBatchFixture33
if ($d.WitnessStatus -ne 'Conflicting GPU arguments' -or $d.SampleResidual -ne '-1') { throw 'Conflicting GPU evidence was treated as reliable.' }
$rows[0].indirect32_conflict_delta=0
$rows[0].indirect32_sampled_delta=10
if ((Read-PatrickBatchFixture33).WitnessStatus -ne 'Incomplete sample accounting') { throw 'Unbalanced sample counts accepted.' }
foreach ($name in 'sampled','bypass','multi') { $rows[0].("indirect33_recovered_${name}_delta")=0 }
foreach ($name in 'sampled','bypass','empty','multi','invalid') { $rows[0].("indirect32_${name}_delta")=0 }
$d=Read-PatrickBatchFixture33
if ($d.WitnessStatus -ne 'No GPU samples' -or $d.ConditionalCommandsRecorded -ne '90') { throw 'CPU submissions inferred GPU success.' }
$rows[0].indirect32_bypass_delta=''
[void](Read-PatrickBatchFixture33)
if (Test-Path -LiteralPath $dest) { throw 'Missing sample counter treated as zero.' }
$rows[0].indirect32_bypass_delta=0
Add-Content -LiteralPath $receipts -Value "$id,Diagnostic,True,True,Complete"
[void](Read-PatrickBatchFixture33)
if (Test-Path -LiteralPath $dest) { throw 'Duplicate receipts counted.' }
'stale' | Set-Content -LiteralPath $dest
@('Generation=34','CaptureMode=Clean','ProfileGpu=False') | Set-Content -LiteralPath $active
& $run -Output $folder
if (Test-Path -LiteralPath $dest) { throw 'Clean drive retained stale GPU evidence.' }
@('Generation=34','CaptureMode=Clean','ProfileGpu=False','DirectVertexRequested=False','IndirectTrialRequested=False') |
    Set-Content -LiteralPath $active
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Clean,True,True,Complete") | Set-Content -LiteralPath $receipts
$rows[17].Complete='True'
foreach ($w in $rows) {
    foreach ($prop in $w.PSObject.Properties) {
        if ($prop.Name -match '^(render|indirect)') { $prop.Value=0 }
    }
}
if ((Read-PatrickBatchFixture33).DirectOffVerified -ne 'True') { throw 'Valid clean control was not verified.' }
foreach ($field in 'indirect32_recorded_delta','render27_draws_delta','render31_immediate_delta','render34_trial_selected_delta') {
    $rows[3].$field=1
    if ((Read-PatrickBatchFixture33).DirectOffVerified -ne 'False') { throw "Active $field accepted in the off control." }
    $rows[3].$field=0
}
Write-Host 'Test 34 verified indirect GPU substitution sample accounting, fallback, session scope and stale data removal.'
