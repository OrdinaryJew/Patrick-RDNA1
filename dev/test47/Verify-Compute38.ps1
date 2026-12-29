param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test47 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute inventory and alias receipts'
[void][IO.Directory]::CreateDirectory($out)
@('Generation=47','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('Segment,BenchmarkEligible','Manual01-20,True','Manual02-21,False') | Set-Content "$out\test47-capture.csv"
$x='39f0e9aeb156a61c'
$y='8bbcbda6008eaa37'
$head='Segment,Program,Queue,Kind,Variant,TX,TY,TZ,X,Y,Z,Calls,Submits,TotalGroups,ZeroCalls,UnknownCalls,MaxRecords,RecordCeiling,Counted,Gated,Clamped,Overflow,FirstEpoch,LastEpoch,FirstMs,LastMs,DetailLoss'
$lines=@($head,
    "20,$x,Main,Direct,2,4,8,1,8,8,1,3,3,192,0,0,1,3,0,0,0,0,23,24,1000,1100,0",
    "20,$x,Main,Direct,2,4,8,1,0,8,1,1,1,0,1,0,1,1,0,0,0,0,24,25,1101,1180,1",
    "20,$x,Async,Direct,2,4,8,1,8,4,1,1,1,32,0,0,1,1,0,0,0,0,24,25,1101,1180,1",
    "20,$y,Main,Indirect,0,8,8,1,0,0,0,5,8,0,0,5,2,9,1,0,0,0,23,24,1000,1100,0",
    "21,$x,Main,Direct,2,4,8,1,8,8,1,1,1,64,0,0,1,1,0,0,0,0,311,311,3000,3000,1",
    "23,$x,Async,Direct,2,4,8,1,8,8,1,3,3,192,0,0,1,3,0,0,0,0,23,24,1000,1100,0")
$lines | Set-Content "$out\patrick-census38.txt"
@('Segment,Epoch,Program,Indirect,CountGated,GroupThreads,Invocations',
    "20,24,$x,0,0,32,2048","20,24,$y,1,0,64,0","20,24,$y,1,0,64,15","20,70,$y,1,0,64,64") |
    Set-Content "$out\patrick-dispatch36.txt"
@('Segment,Epoch,Program,Queue,Kind,Binding,Slot,Dword,Write,Prior,Status,Dimension,Bytes,Width,Height,DepthOrArray,Levels,Format,FirstMip,MipCount,FirstSlice,SliceCount,Observed,SameResource,SameSample,BackingRemaining',
    "20,23,$x,Main,Direct,SRV,0,424,0,OtherDimension,Image,Texture3D,0,16,8,8,3,45,1,2,,,Unknown,Unknown,Unknown,",
    "20,24,$x,Main,Direct,SRV,0,424,0,OtherDimension,Image,Texture3D,0,16,8,8,3,45,1,2,,,Unknown,Same,Unknown,",
    "20,24,$x,Main,Direct,RootSRV,2,0,0,UnknownSize,UnknownSizeBounded,,0,0,0,0,0,0,,,,,Unknown,Unknown,Unknown,1024") |
    Set-Content "$out\patrick-bindings38.txt"
@('Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images,Unresolved,Special,Truncated',
    "20,$x,Async,Direct,$y,Main,Indirect,Counter,OtherQueue,1,2,8,0,0,0,0",
    "20,$x,Async,Direct,$y,Main,Indirect,Counter,OtherQueue,1,1,4,0,0,0,0",
    "20,0000000000000000,Main,Direct,$y,Main,Indirect,Survey,Sample,0,3,0,0,2,1,1") |
    Set-Content "$out\patrick-edges38.txt"
& "$PSScriptRoot\Compute38.ps1" -Output $out
$health=@(Import-Csv "$out\test47-census-health.csv")
$rows=@(Import-Csv "$out\test47-census.csv")
$direct=$rows | Where-Object { $_.Queue -eq 'Main' -and $_.Segment -eq 'Manual01-20' -and $_.Kind -eq 'Direct' }
$indirect=$rows | Where-Object Kind -eq Indirect
if ($health.Count -ne 2 -or $health[0].RecordedCalls -ne '10' -or $health[0].HardwareJoined -ne '3' -or
    $health[0].HardwareUnmatched -ne '1' -or $health[0].OtherCommandRows -ne '1' -or
    $health[0].RecordedSpanMs -ne '180' -or $health[0].DetailLossCumulative -ne '1' -or
    $health[1].RecordedCalls -ne '1' -or $rows.Count -ne 4 -or $direct.TotalGroups -ne '192' -or
    $direct.ZeroCalls -ne '1' -or $direct.MultipleShapes -ne 'True' -or $indirect.UnknownCalls -ne '5' -or
    $indirect.RecordCeiling -ne '9') {throw 'Census lost queue or indirect-work distinction'}
$sample=Import-Csv "$out\test47-dispatch-evidence.csv" | Where-Object Kind -eq Indirect
$b=Import-Csv "$out\test47-compute-bindings.csv" | Where-Object Binding -eq SRV
$rootBinding=Import-Csv "$out\test47-compute-bindings.csv" | Where-Object Binding -eq RootSRV
$edge=Import-Csv "$out\test47-dependencies.csv" | Where-Object Role -eq Counter
if ($sample.UnknownSamples -ne '1' -or $sample.EmptySamples -ne '1' -or $b.SameResource -ne '1' -or
    $b.Samples -ne '2' -or $b.MipCount -ne '2' -or $rootBinding.BackingRemaining -ne '1024' -or
    $rootBinding.Bytes -ne '0' -or $edge.Hits -ne '3' -or $edge.OverlapBytes -ne '12') {
    throw 'Statistics or sampled dependency evidence lost'
}
$lines + @($lines[1].Replace(',192,',',191,'),$lines[4].Replace(',0,0,5,2,',',0,1,5,2,'),'20,partial') |
    Set-Content "$out\patrick-census38.txt"
[IO.File]::Delete("$out\patrick-bindings38.txt")
& "$PSScriptRoot\Compute38.ps1" -Output $out
$health=@(Import-Csv "$out\test47-census-health.csv")
if ($health[0].CommandStatus -ne 'Partial' -or $health[0].BadCommandRows -ne '3' -or
    $health[0].RecordedCalls -ne '10' -or $health[0].BindingStatus -ne 'Unavailable' -or
    [IO.File]::Exists("$out\test47-compute-bindings.csv")) { throw 'Invalid data accepted or stale bindings retained' }
'Generation=37' | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Compute38.ps1" -Output $out
if ([IO.File]::Exists("$out\test47-census.csv")) { throw 'Mixed generation census' }
