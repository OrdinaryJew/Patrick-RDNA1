param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test33 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'batches33'
$id='Manual01-110'
$sub=Join-Path $folder $id
[void][IO.Directory]::CreateDirectory($sub)
$dest=Join-Path $folder 'test33-batches.csv'
$run=Join-Path $PSScriptRoot 'Batches.ps1'
$active=Join-Path $folder 'active-profile.txt'
$windowsFile=Join-Path $sub 'bottleneck-windows.csv'
$totalsFile=Join-Path $folder 'probe-totals.csv'
$receipts=Join-Path $folder 'test33-capture.csv'
@('Generation=33','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content -LiteralPath $active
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
$totals=[ordered]@{indirect32_pipelines_total=5}
foreach ($name in $newValues.Keys) { $totals["indirect33_${name}_total"]=2*$newValues[$name] }
foreach ($name in $values.Keys) { $totals["indirect32_${name}_total"]=2*$values[$name] }
[pscustomobject]$totals | Export-Csv -LiteralPath $totalsFile -NoTypeInformation
$rows=@(0..17 | ForEach-Object {
    $w=[ordered]@{StartSecond=$_*10;Complete='True';native_present_ok_delta=93}
    foreach ($name in $values.Keys) { $w["indirect32_${name}_delta"]=if ($_ -eq 0) { $values[$name] } else { 0 } }
    foreach ($name in $newValues.Keys) { $w["indirect33_${name}_delta"]=if ($_ -eq 0) { $newValues[$name] } else { 0 } }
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
Remove-Item -LiteralPath $totalsFile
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
@('Generation=33','CaptureMode=Clean','ProfileGpu=False') | Set-Content -LiteralPath $active
& $run -Output $folder
if (Test-Path -LiteralPath $dest) { throw 'Clean drive retained stale GPU evidence.' }
Write-Host 'Test 33 verified indirect GPU substitution sample accounting, fallback, session scope and stale data removal.'
