param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'consumer evidence 41'
[void][IO.Directory]::CreateDirectory($out)
$profile=Join-Path $out 'active-profile.txt'
$inventory=Join-Path $out 'test59-compute-inventory.csv'
$summary=Join-Path $out 'test59-consumers.csv'
$writers=Join-Path $out 'test59-producers.csv'
$check=Join-Path $PSScriptRoot 'Consumers41.ps1'
$id='Manual01-100'
$mesh='45f081396c2c59ba'
$other='ff2afa5e9a460ff0'
$writer='000000000000000a'
$unknown='000000000000000b'
$hot='39f0e9aeb156a61c'
$second='8bbcbda6008eaa37'
@('Generation=59','CaptureMode=Diagnostic','ProfileGpu=True','Static41=Candidate') | Set-Content $profile
@('Segment,DependencyStatus,BadDependencyRows',"$id,Observed,0") | Set-Content "$out\test59-census-health.csv"
@('Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images',
    "$id,$writer,Main,Direct,$mesh,Main,Mesh,Read,OtherList,0,213,69344,0",
    "$id,$writer,Main,Indirect,$mesh,Main,MeshArgs,Arguments,SameList,0,32,128,0",
    "$id,$writer,Main,Indirect,$other,Main,Mesh,Read,OtherEpoch,1,32,128,0",
    "$id,$writer,Main,Direct,$second,Main,Pixel,Read,OtherList,0,7,434,0",
    "$id,$writer,Async,Direct,$mesh,Main,Mesh,Read,OtherQueue,0,31,0,31",
    "$id,$unknown,Main,Direct,$mesh,Main,Mesh,Read,SameList,0,1,16,0",
    "$id,$hot,Main,Direct,$other,Main,Mesh,Overwrite,SameList,0,1,16,0",
    "$id,$second,Main,Direct,$mesh,Main,Mesh,Survey,Sample,0,3,0,0",
    "$id,$hot,Main,Mesh,$mesh,Main,Mesh,Read,OtherList,0,2,128,0",
    "Manual02-200,$hot,Main,Direct,$mesh,Main,Mesh,Read,SameList,0,1,16,0") |
    Set-Content "$out\test59-dependencies.csv"
@('Segment,Capture,Arm,StaticArm,Mesh,Pixel,Evidence,StoredSkipObserved,StoredCommandSkips,StoredDispatchAudits,DirectVertexCommandSkips,SealedInputs,UnsealedInputs',
    "$id,Diagnostic,Candidate,Candidate,$mesh,0000000000000001,Stored skip,True,2,3,0,9,12",
    "$id,Diagnostic,Candidate,Candidate,$mesh,0000000000000002,Direct vertex only,False,0,0,2,0,3",
    "$id,Diagnostic,Candidate,Candidate,$other,0000000000000003,Audit conflict,False,11,8,2,0,3",
    "Session,Diagnostic,Candidate,Candidate,$mesh,0000000000000001,Stored skip,True,44,5,0,3,0") |
    Set-Content "$out\test59-gate-pairs.csv"
@('Segment,Mesh,Pixel,FullStored',"$id,$mesh,0000000000000001,2") | Set-Content "$out\test59-static-pairs.csv"
$rows=@('Segment,Queue,Program,Timed,TimedFrames,MsPerTimedFrame,ProgramBindingSamples,UnresolvedBindings,BindingObservations,ResolvedViewObservations,MostFrequentRemainingIssue',
    "$id,Main,$writer,True,1900,0.25,3,0,12,12,",
    "$id,Async,$writer,True,1900,0.7,3,1,12,11,RootRange",
    "$id,Main,$hot,True,1900,6.7,11,9,12,4,RootRange",
    "$id,Main,$second,True,1900,3.1,,,,,")
$rows | Set-Content $inventory
& $check -Output $out
$all=@(Import-Csv $summary)
$main=$all | Where-Object { $_.WriterQueue -ceq 'Main' -and $_.Mesh -ceq 'All' }
$parallel=$all | Where-Object { $_.WriterQueue -ceq 'Async' -and $_.Mesh -ceq 'All' }
$target=$all | Where-Object { $_.WriterQueue -ceq 'Main' -and $_.Mesh -ceq $mesh }
$producers=@(Import-Csv $writers)
$focus=@($producers | Where-Object Focus -ceq 'Hot compute')
if ($main.PossibleWriters -ne '2' -or $main.TimedWriters -ne '1' -or $main.TimedWholeProgramsMsPerFrame -ne '0.25' -or
    $main.SharedAcrossMeshes -ne '1' -or $main.WithNonMeshReaders -ne '1' -or $main.MissingBindingEvidence -ne '1' -or
    $main.SameListWriters -ne '2' -or $parallel.PossibleWriters -ne '1' -or $parallel.TimedWholeProgramsMsPerFrame -ne '0.7' -or
    $parallel.IncompleteBindings -ne '1' -or $target.PixelPairs -ne '2' -or $target.StoredCommandSkips -ne '2' -or
    $target.SeparateStoredAudits -ne '3' -or $target.UnsealedInputs -ne '15' -or $target.LiveVertexSkips -ne '2' -or
    $producers.Count -ne 5 -or $focus.Count -ne 2 -or $focus[0].BindingEvidence -ne 'Incomplete' -or
    @($focus | Where-Object MeshPrograms -ne '0').Count -or @($all | Where-Object RemovalProven -ne 'False').Count) {
    throw 'Consumer study conflated queue times, readers, sampled commands, unknowns or unrelated workloads.'
}
$rows+$rows[1] | Set-Content $inventory
$failed=$false
try { & $check -Output $out } catch { $failed=$true }
if (!$failed -or (Test-Path $summary) -or (Test-Path $writers)) { throw 'Duplicate timings or stale outputs accepted' }
$rows | Set-Content $inventory
& $check -Output $out
@('Generation=59','CaptureMode=Clean','ProfileGpu=False','Static41=Candidate') | Set-Content $profile
& $check -Output $out
if ((Test-Path $summary) -or (Test-Path $writers)) { throw 'Clean driver inherited diagnostic writer claims' }
Write-Host 'Test 59 verified distinct possible writers, overlapping mesh families, extra readers and unresolved bindings.'
