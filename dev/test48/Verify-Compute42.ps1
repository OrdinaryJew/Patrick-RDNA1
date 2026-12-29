param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test48 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'producer drill down'
[void][IO.Directory]::CreateDirectory($out)
$scriptPath=Join-Path $PSScriptRoot 'Compute42.ps1'
$focus=Join-Path $out 'test48-compute-focus.csv'
$links=Join-Path $out 'test48-compute-links.csv'
$sites=Join-Path $out 'test48-compute-sites.csv'
$id='Manual01-100'
$one='39f0e9aeb156a61c'
$two='8bbcbda6008eaa37'
$data='af2fa61072fabb44'
$mesh='ff2afa5e9a460ff0'
$other='45f081396c2c59ba'
@('Generation=48','CaptureMode=Diagnostic','ProfileGpu=True','Static41=Candidate') | Set-Content "$out\active-profile.txt"
@('Segment,DependencyStatus,BadDependencyRows,HardwareStatus,BindingStatus,DetailLossCumulative',
    "$id,Observed,0,Observed,Observed,0") | Set-Content "$out\test48-census-health.csv"
@('Segment,Queue,Program,Timed,TimedFrames,MsPerTimedFrame,ProgramBindingSamples,UnresolvedBindings,BindingObservations,ResolvedViewObservations,MostFrequentRemainingIssue',
    "$id,Main,$data,True,500,0.192,6,0,16,16,",
    "$id,Async,$data,True,500,0.03,4,0,16,16,",
    "$id,Main,$one,True,500,6.8,22,3,55,51,PlacedEventImage",
    "$id,Main,$two,True,500,3.2,16,1,22,21,UnknownSize") | Set-Content "$out\test48-compute-inventory.csv"
$rows=@('Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images,Unresolved,Special,Truncated,Evidence',
    "$id,$data,Main,Direct,$mesh,Main,Mesh,Read,SameList,0,17,4096,0,0,0,0,Alias",
    "$id,$data,Main,Indirect,$mesh,Main,MeshArgs,Arguments,SameList,0,18,1024,0,0,0,0,Alias",
    "$id,$data,Main,Indirect,$other,Main,Mesh,Read,SameList,0,5,0,5,0,0,0,Alias",
    "$id,$data,Async,Direct,$mesh,Main,Mesh,Read,OtherQueue,0,24,8192,0,0,0,0,Alias",
    "$id,$one,Main,Direct,$data,Main,Indirect,Read,OtherList,0,64,2048,0,0,0,0,Alias",
    "$id,$two,Main,Indirect,$data,Main,Direct,Overwrite,SameList,0,8,0,8,0,0,0,Alias",
    "$id,$two,Main,Indirect,$mesh,Main,Mesh,Survey,Sample,0,3,0,0,1,0,0,Sample",
    "Manual02-101,$one,Main,Direct,$mesh,Main,Mesh,Read,SameList,0,500,65536,0,0,0,0,Alias")
$rows | Set-Content "$out\test48-dependencies.csv" -Encoding UTF8
@('Segment,Capture,Arm,StaticArm,Mesh,Pixel,Evidence,StoredSkipObserved,StoredCommandSkips,StoredDispatchAudits,DirectVertexCommandSkips,SealedInputs,UnsealedInputs',
    "$id,Diagnostic,Candidate,Candidate,$mesh,0000000000000001,Stored skip,True,2,3,0,9,12") |
    Set-Content "$out\test48-gate-pairs.csv"
@('Segment,Mesh,Pixel,FullStored',"$id,$mesh,0000000000000001,2") | Set-Content "$out\test48-static-pairs.csv"
@('Segment,Program,Kind,Gated,GroupThreads,Queue,GpuSamples,EmptySamples,Invocations,ExactGroupsInSamples,UnknownSamples,Scope',
    "$id,$one,Direct,0,32,Main,5,0,326400,10200,0,Sample",
    "$id,$two,Indirect,1,32,Main,5,0,132641,3316,1,Sample") | Set-Content "$out\test48-dispatch-evidence.csv"
@('Segment,Program,Queue,Kind,Binding,Slot,Dword,Write,Status,Samples',
    "$id,$one,Main,Direct,SRV,0,24,0,PlacedEventImage,64",
    "$id,$two,Main,Indirect,UAV,1,32,1,Image,16") | Set-Content "$out\test48-compute-bindings.csv"
& "$PSScriptRoot\Consumers41.ps1" -Output $out
& $scriptPath -Output $out
$writers=@(Import-Csv $focus)
$main=$writers | Where-Object { $_.Queue -ceq 'Main' -and $_.Program -ceq $data }
$async=$writers | Where-Object Queue -ceq 'Async'
$screen=$writers | Where-Object Program -ceq $one
$indirect=$writers | Where-Object Program -ceq $two
$edges=@(Import-Csv $links)
$views=@(Import-Csv $sites)
if ($writers.Count -ne 4 -or $edges.Count -ne 6 -or $views.Count -ne 2 -or
    $main.SameListMeshBufferRows -ne 1 -or $main.SameListMeshImageRows -ne 1 -or
    $main.SameListControlRows -ne 1 -or $main.StoredFamiliesWithBufferOverlap -ne 1 -or
    $async.SameListMeshBufferRows -ne 0 -or $async.StoredFamiliesWithBufferOverlap -ne 0 -or
    $screen.NonMeshReaderGroups -ne 1 -or $screen.SameListMeshBufferRows -ne 0 -or
    $screen.MeanGroupsInGpuSamples -ne 2040 -or $screen.UnresolvedSiteRows -ne 1 -or
    $indirect.SameListOverwriteRows -ne 1 -or $indirect.MeanGroupsInGpuSamples -or $indirect.NonMeshReaderGroups -ne 0 -or
    @($edges | Where-Object { $_.VersionedRangeVerified -ne 'False' -or $_.RemovalProven -ne 'False' }).Count -or
    @($writers | Where-Object { $_.AttributedSavedMs -or $_.RemovalProven -ne 'False' }).Count) {
    throw "Compute overlap classes, timing or evidence boundaries failed. $($writers | ConvertTo-Json -Compress)"
}
# Changed consumer ledger must not be accepted using the old producer map.
($rows | Where-Object { $_ -notlike '*OtherQueue*' }) | Set-Content "$out\test48-dependencies.csv" -Encoding UTF8
$rejected=$false
try { & $scriptPath -Output $out } catch { $rejected=$true }
if (!$rejected -or (Test-Path $focus) -or (Test-Path $sites) -or (Test-Path $links)) { throw 'Inconsistent dependencies accepted' }
$rows | Set-Content "$out\test48-dependencies.csv" -Encoding UTF8
& $scriptPath -Output $out
@('Generation=48','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $scriptPath -Output $out
if ((Test-Path $focus) -or (Test-Path $sites) -or (Test-Path $links)) { throw 'Clean run inherited producer evidence' }
Write-Host 'Verified distinct compute producers, data versus arguments, overwrite evidence, sampled GPU counts and stale-report rejection.'
