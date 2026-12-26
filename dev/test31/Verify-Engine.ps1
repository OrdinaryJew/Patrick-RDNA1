[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test31 *') { throw 'Expected isolated fixture' }
$dir=Join-Path $Root 'engine27'
$id='Manual01-172'
$segment=Join-Path $dir $id
[void][IO.Directory]::CreateDirectory($segment)
$run="$PSScriptRoot\Engine.ps1"
$engine="$dir\test31-engine.csv"
$hot="$dir\test31-hot-programs.csv"
function Set-Mode31($mode,$enabled,$profiled) {
    @('Generation=31',"CaptureMode=$mode","ProfileGpu=$profiled","LocalReuseRequested=$enabled") | Set-Content "$dir\active-profile.txt"
    @('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,$mode,True,True,Complete") | Set-Content "$dir\test31-capture.csv"
}
Set-Mode31 Diagnostic $true $true
$summary=@('Segment,Mode,Frames,TimingCoveragePct,ComputeMs,RejectedRows,RejectedInputs,InputSlots,Sampled30sPeriods',
    "$id,Diagnostic,2000,95.01,40.5,0,0,1,6")
$summary | Set-Content "$dir\test31-compute-summary.csv"
$shader='39f0e9aeb156a61c'
@('Segment,Program,WholeProgramMs,Samples,Sampled30sPeriods,FollowUp',"$id,$shader,7.23,12,6,Inspect") | Set-Content "$dir\test31-compute.csv"
@('Segment,Program,Samples,WholeBufferReads,PartialReads,WriteHazards,InPlaceSamples,Unavailable,HeapFeed,ShadowOwned,UnmappedPiece,RegionOwned,ReadFailed,ChangedObservedContent,LinkedSamples',
    "$id,$shader,12,2,1,2,0,7,1,2,3,0,1,2,1") | Set-Content "$dir\test31-compute-inputs.csv"
$w=[ordered]@{StartSecond=0;Complete='True';native_present_ok_delta=110;indirect_compute_parts_delta=10}
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 31 | Where-Object { $_ -match '^compute(27|31)_' })
if ($keys.Count -ne 26) { throw 'Wrong number of Patrick Compute counters' }
foreach ($program in '39f0','8bbc','df11','2dc3','776d') {
    foreach ($type in 'adjacent_pairs','input_changes') {
        if ($keys -cnotcontains ('compute31_'+$program+'_'+$type)) { throw 'Missing adjacent program counter' }
    }
}
if ($keys -cnotcontains 'compute31_third_way_hits' -or $keys -cnotcontains 'compute31_third_way_bytes') {
    throw 'Missing third-way upload evidence'
}
foreach ($key in $keys) { $w[$key+'_delta']=0 }
$w.compute31_third_way_hits_delta=2
$w.compute31_third_way_bytes_delta=128
$w.compute31_39f0_adjacent_pairs_delta=2
$w.compute31_39f0_input_changes_delta=1
$w.compute27_single_gates_delta=3
$w.compute27_split_gates_delta=4
$w.compute27_regular_records_delta=3
$w.compute27_table_hits_delta=8
$w.compute27_table_misses_delta=2
$w.compute27_table_bytes_delta=2048
$w.compute27_multi_hits_delta=3
$w.compute27_focus_tables_delta=16
$w.compute27_focus_hits_delta=2
$w.compute27_mask_plans_delta=8
$w.compute27_mask_skips_delta=2
$w.compute27_hot_buffers_delta=12
$w.compute27_hot_guarded_delta=4
$w.compute27_hot_blocked_delta=8
function Test-Drive31([int]$Repeat=0) {
    0..17 | ForEach-Object {
        $w.StartSecond=if ($Repeat -and $_ -eq 1) { 0 } else { 10*$_ }
        [pscustomobject]$w
    } | Export-Csv "$segment\bottleneck-windows.csv" -NoTypeInformation
    & $run -Output $dir
}
Test-Drive31
$r=Import-Csv $engine
$p=Import-Csv $hot
if ($r.Status -ne 'Diagnostic counters' -or $r.GateCoveragePct -ne '70' -or $r.UploadHitPct -ne '80' -or
    $r.UploadBytesAvoided -ne '36864' -or $r.BlockedReads -ne '144' -or $r.ComputeMs -ne '40.5' -or
    $r.ThirdWayHits -ne '36' -or $r.ThirdWayBytesWithinTotal -ne '2304' -or
    $p.AdjacentPairs -ne '36' -or $p.ChangedVisibleInputs -ne '18' -or $p.VisibleInputChangePct -ne '50' -or
    $p.Program -ne $shader -or $p.InputEvidence -ne 'True' -or $p.SlotUnmappedPiece -ne '3' -or $p.SlotSamples -ne '12') {
    throw 'Engine evidence did not match the native schema or hot program'
}
$w.compute31_third_way_bytes_delta=4096
$w.compute31_39f0_input_changes_delta=3
Test-Drive31
$r=Import-Csv $engine
$p=Import-Csv $hot
if ($r.Status -ne 'Counter conflict' -or $r.ThirdWayHits -or $r.ThirdWayBytesWithinTotal -or
    $p.AdjacentEvidence -ne 'Counter conflict' -or $p.VisibleInputChangePct -or $p.AdjacentPairs) {
    throw 'Conflicting total or adjacent counters accepted'
}
$w.compute31_third_way_bytes_delta=128
$w.compute31_39f0_input_changes_delta=0
$w.compute31_39f0_adjacent_pairs_delta=0
Test-Drive31
$p=Import-Csv $hot
if ($p.AdjacentEvidence -ne 'No adjacent sample' -or $p.VisibleInputChangePct) {
    throw 'Missing neighbor mistaken for stable bindings'
}
$partialRows=@(Import-Csv "$segment\bottleneck-windows.csv")
$partialRows[17].Complete='False'
$partialRows[17].compute27_table_hits_delta='9000000'
$partialRows | Export-Csv "$segment\bottleneck-windows.csv" -NoTypeInformation
& $run -Output $dir
$r=Import-Csv $engine
if ($r.Windows -ne 17 -or $r.CoveredSeconds -ne 170 -or $r.UploadHits -ne 136 -or $r.ComputeMs -or
    (Test-Path $hot)) { throw 'Partial interval contaminated GPU survey or lost compute counters' }
$w.compute27_multi_hits_delta=9
Test-Drive31
$r=Import-Csv $engine
if ($r.Status -ne 'Counter conflict' -or $r.UploadBytesAvoided -or $r.GateCoveragePct) { throw 'Conflicting upload counters accepted' }
$w.compute27_multi_hits_delta=3
$w.indirect_compute_parts_delta=11
Test-Drive31
$r=Import-Csv $engine
if ($r.GateCoveragePct -or $r.Status -ne 'Check indirect coverage') { throw 'Unknown GPU gate coverage treated as complete' }
$w.indirect_compute_parts_delta=10
@($summary[0],$summary[1].Replace(',0,0,1,6',',0,1,1,6')) | Set-Content "$dir\test31-compute-summary.csv"
Test-Drive31
$p=Import-Csv $hot
if ($p.InputEvidence -ne 'False' -or $p.SlotSamples) { throw 'Invalid input evidence accepted' }
@($summary[0],$summary[1],$summary[1]) | Set-Content "$dir\test31-compute-summary.csv"
Test-Drive31
if ((Test-Path $hot) -or (Import-Csv $engine).ComputeMs) { throw 'Duplicate timing accepted' }
Test-Drive31 1
if ((Test-Path $engine) -or (Test-Path $hot)) { throw 'Repeated 10-second window accepted' }
Set-Mode31 Clean $false $false
foreach ($key in $keys) { $w[$key+'_delta']=0 }
Test-Drive31
$r=Import-Csv $engine
if ($r.Status -ne 'Control' -or $r.GateCoveragePct -or $r.BlockedReads -or (Test-Path $hot)) { throw 'Clean control reported GPU observations' }
