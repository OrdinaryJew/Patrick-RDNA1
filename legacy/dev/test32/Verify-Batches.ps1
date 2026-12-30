param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test32 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'batches32'
$id='Manual01-110'
$sub=Join-Path $folder $id
[void][IO.Directory]::CreateDirectory($sub)
$dest=Join-Path $folder 'test32-batches.csv'
$run=Join-Path $PSScriptRoot 'Batches.ps1'
$active=Join-Path $folder 'active-profile.txt'
$windowsFile=Join-Path $sub 'bottleneck-windows.csv'
$totalsFile=Join-Path $folder 'probe-totals.csv'
$receipts=Join-Path $folder 'test32-capture.csv'
@('Generation=32','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content -LiteralPath $active
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content -LiteralPath $receipts

$values=[ordered]@{
    candidates=100; unsafe=2; observe=3; resolve_failed=1; prepared=94
    fallback=4; recorded=90; sampled=9; bypass=2; empty=3; multi=3; invalid=1; conflict=0
}
$totals=[ordered]@{indirect32_pipelines_total=5}
foreach ($name in $values.Keys) { $totals["indirect32_${name}_total"]=2*$values[$name] }
[pscustomobject]$totals | Export-Csv -LiteralPath $totalsFile -NoTypeInformation
$rows=@(0..17 | ForEach-Object {
    $w=[ordered]@{StartSecond=$_*10;Complete='True';native_present_ok_delta=93}
    foreach ($name in $values.Keys) { $w["indirect32_${name}_delta"]=if ($_ -eq 0) { $values[$name] } else { 0 } }
    [pscustomobject]$w
})
function Read-PatrickBatchFixture32 {
    $rows | Export-Csv -LiteralPath $windowsFile -NoTypeInformation
    & $run -Output $folder
    if ([IO.File]::Exists($dest)) { Import-Csv -LiteralPath $dest }
}
$all=@(Read-PatrickBatchFixture32)
$d=$all[1]
if ($all.Count -ne 2 -or $all[0].Scope -ne 'Session' -or $all[0].SessionPipelines -ne '5' -or
    $all[0].SingleGroupSamples -ne '4' -or $d.SessionPipelines -or $d.Scope -ne 'Drive' -or $d.Segment -ne $id -or
    $d.Seconds -ne '180' -or $d.ConditionalCommandsRecorded -ne '90' -or $d.RetiredArgumentSamples -ne '9' -or
    $d.SingleGroupSamples -ne '2' -or $d.PreservedForDiscovery -ne '3' -or $d.OversizeSamples -ne '1' -or
    $d.SampleResidual -ne '0' -or $d.ResolveResidual -ne '0' -or $d.RecordResidual -ne '0' -or
    $d.WitnessStatus -ne 'Single-group substitution observed') { throw 'Recorded commands, valid samples or session counts were conflated.' }
Remove-Item -LiteralPath $totalsFile
$rows[17].Complete='False'
$rows[17].indirect32_bypass_delta=999
$d=Read-PatrickBatchFixture32
if ($d.Seconds -ne '170' -or $d.SingleGroupSamples -ne '2' -or $d.Coverage -ne 'Partial') { throw 'Partial window counted.' }
$rows[0].indirect32_conflict_delta=1
$d=Read-PatrickBatchFixture32
if ($d.WitnessStatus -ne 'Conflicting GPU arguments' -or $d.SampleResidual -ne '-1') { throw 'Conflicting GPU evidence was treated as reliable.' }
$rows[0].indirect32_conflict_delta=0
$rows[0].indirect32_sampled_delta=10
if ((Read-PatrickBatchFixture32).WitnessStatus -ne 'Incomplete sample accounting') { throw 'Unbalanced sample counts accepted.' }
foreach ($name in 'sampled','bypass','empty','multi','invalid') { $rows[0].("indirect32_${name}_delta")=0 }
$d=Read-PatrickBatchFixture32
if ($d.WitnessStatus -ne 'No GPU samples' -or $d.ConditionalCommandsRecorded -ne '90') { throw 'CPU submissions inferred GPU success.' }
$rows[0].indirect32_bypass_delta=''
[void](Read-PatrickBatchFixture32)
if (Test-Path -LiteralPath $dest) { throw 'Missing sample counter treated as zero.' }
$rows[0].indirect32_bypass_delta=0
Add-Content -LiteralPath $receipts -Value "$id,Diagnostic,True,True,Complete"
[void](Read-PatrickBatchFixture32)
if (Test-Path -LiteralPath $dest) { throw 'Duplicate receipts counted.' }
'stale' | Set-Content -LiteralPath $dest
@('Generation=32','CaptureMode=Clean','ProfileGpu=False') | Set-Content -LiteralPath $active
& $run -Output $folder
if (Test-Path -LiteralPath $dest) { throw 'Clean drive retained stale GPU evidence.' }
Write-Host 'Test 32 verified indirect GPU substitution sample accounting, fallback, session scope and stale data removal.'
