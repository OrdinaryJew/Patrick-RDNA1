param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test45 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'masks34'
$id='Manual01-110'
$sub=Join-Path $folder $id
[void][IO.Directory]::CreateDirectory($sub)
$run=Join-Path $PSScriptRoot 'Masks.ps1'
$active=Join-Path $folder 'active-profile.txt'
$windowsFile=Join-Path $sub 'bottleneck-windows.csv'
$totalsFile=Join-Path $folder 'probe-totals.csv'
$receipt=Join-Path $folder 'test45-capture.csv'
$upload=Join-Path $folder 'test45-upload-reuse.csv'
$targets=Join-Path $folder 'test45-compute-targets.csv'
$sampleFile=Join-Path $folder 'test45-samples.csv'
@('Generation=45','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content -LiteralPath $active
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete",
    'Manual02-222,Diagnostic,True,False,Partial') | Set-Content -LiteralPath $receipt
$v=[ordered]@{
    victim_hits=5; victim_bytes=1024; pair_hits=7; pair_words=50; pair_left=3; pair_right=2; pair_both=2; pair_misses=9
    observed_calls=20; observed_parts=30; observed_split=5; observed_clamped=2; observed_counted=0
    observed_args=4; observed_unavailable=1; observed_capacity=3
}
$totals=[ordered]@{}
foreach ($name in $v.Keys) { $totals["compute34_${name}_total"]=2*$v[$name] }
[pscustomobject]$totals | Export-Csv -LiteralPath $totalsFile -NoTypeInformation
$windows=@(0..17 | ForEach-Object {
    $w=[ordered]@{StartSecond=$_*10; Complete='True'; native_present_ok_delta=93}
    foreach ($name in $v.Keys) { $w["compute34_${name}_delta"]=if ($_ -eq 0) { $v[$name] } else { 0 } }
    [pscustomobject]$w
})
$windows | Export-Csv -LiteralPath $windowsFile -NoTypeInformation
@('Segment,Program,WholeProgramMs,Epochs,Samples,Direct,Indirect,Sampled30sPeriods',
    "$id,39f0e9aeb156a61c,7.1,2,4,4,0,1","$id,191ecaed66eea3b1,0.71,2,2,0,2,1",
    'Manual02-222,191ecaed66eea3b1,10,1,1,0,1,1') | Set-Content -LiteralPath "$folder\test45-compute.csv"
@('Segment,Program,Kind,Slot,Dword,ViewBytes,Observations,AdjacentPairs,ChangedBytes,UnchangedBytes,EmptyRecords,OversizeRecords',
    "$id,39f0e9aeb156a61c,SRV,0,400,655360,8,4,1,3,0,0",
    "$id,39f0e9aeb156a61c,SRV,0,64,448000,2,1,1,0,0,0",
    "$id,191ecaed66eea3b1,Argument,0,0,12,2,1,1,0,1,0") | Set-Content -LiteralPath $sampleFile
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $upload)
if ($r.Count -ne 2 -or $r[0].Scope -ne 'Session' -or $r[0].AdditionalLogicalBytes -ne '2448' -or
    $r[1].Segment -ne $id -or $r[1].AdditionalLogicalBytes -ne '1224' -or $r[1].ScheduledArgumentCopies -ne '4' -or
    $r[1].UploadCountsBalanced -ne 'True' -or $r[1].CallCountsBalanced -ne 'True' -or $r[1].Seconds -ne '180') {
    throw 'Test 45 mixed session, drive or upload units'
}
$all=@(Import-Csv -LiteralPath $targets)
$primary=@($all | Where-Object Program -EQ '39f0e9aeb156a61c')
$indirect=@($all | Where-Object Program -EQ '191ecaed66eea3b1')
if ($all.Count -ne 20 -or $primary.Count -ne 1 -or $indirect.Count -ne 1 -or
    $primary[0].SrvSites -ne '2' -or $primary[0].WindowPairs -ne '5' -or $primary[0].ChangedWindows -ne '2' -or
    $indirect[0].ArgumentReads -ne '2' -or $indirect[0].ChangedArguments -ne '1' -or
    $indirect[0].WholeProgramMs -ne '0.71' -or $all[-1].HasTiming -ne 'False' -or $all[-1].WholeProgramMs) {
    throw 'Test 45 mixed epochs, claims or missing GPU timings'
}

# Boundary skew may expose a partial update. Keep the raw sample, suppress
# derived claims. A duplicate sample must invalidate the affected report.
$windows[0].compute34_pair_hits_delta=1
$windows[0].compute34_observed_parts_delta=0
$windows | Export-Csv -LiteralPath $windowsFile -NoTypeInformation
"$id,191ecaed66eea3b1,Argument,0,0,12,2,1,1,0,1,0" | Add-Content -LiteralPath $sampleFile
& $run -Output $folder -WarningAction SilentlyContinue
$r=@(Import-Csv -LiteralPath $upload)
if ($r.Count -ne 2 -or $r[1].UploadCountsBalanced -ne 'False' -or $r[1].AdditionalLogicalBytes -or
    $r[1].CallCountsBalanced -ne 'False' -or $r[1].PartsPerCall -or [IO.File]::Exists($targets)) {
    throw 'Test 45 accepted invalid evidence'
}
$windows[0].compute34_victim_bytes_delta='?'
$windows | Export-Csv -LiteralPath $windowsFile -NoTypeInformation
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $upload)
if ($r.Count -ne 1 -or $r[0].Scope -ne 'Session') { throw 'Malformed drive leaked into the session' }
@('Generation=45','CaptureMode=Clean','ProfileGpu=False') | Set-Content -LiteralPath $active
& $run -Output $folder
if ([IO.File]::Exists($targets) -or [IO.File]::Exists($upload)) { throw 'Stale diagnostic evidence survived' }
