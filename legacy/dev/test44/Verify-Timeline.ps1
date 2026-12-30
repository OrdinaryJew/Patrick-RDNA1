param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test44 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'timeline investigation'
$dir=Join-Path $out 'Manual01-10000'
[void][IO.Directory]::CreateDirectory($dir)
@('Generation=44','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,Status,ManualEnded,ManualComplete,BenchmarkEligible,Rows','Manual01-10000,Diagnostic,Complete,True,True,True,2') |
    Set-Content "$out\test44-capture.csv"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
  'Start,Manual01,10000,1000,180,2026-01-01T00:00:00Z',
  'End,Manual01,10000,1000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('CaptureStartUTC=2026-01-01T00:00:00+00:00','CaptureEndUTC=2026-01-01T00:03:00+00:00',
  'RequestedSeconds=180','Scene=Manual01','Marked=True') | Set-Content "$dir\capture-clock.txt"
$present=@('TimeInQPC,ProcessID,SwapChainAddress,CPUStartQPC,MsCPUBusy,MsInPresentAPI,MsBetweenPresents,MsGPULatency,MsRenderPresentLatency,MsGPUTime,MsGPUBusy,MsGPUWait,MsUntilDisplayed,MsBetweenDisplayChange',
  '10000,1,1,9996,4,6,10,4,10,10,9,1,10,10',
  '10010,1,1,10006,4,6,10,4,110,110,109,1,110,10',
  '10120,1,1,10116,4,6,110,4,10,10,10,0,10,110')
$present | Set-Content "$out\continuous.csv"
@('PresentOrdinal,OffsetMs,MsBetweenPresents,NativeMatch,submission_wait_us','9,10,10,Aligned,35','10,120,110,Aligned,7000') |
    Set-Content "$dir\pacing.csv"
@('TimingStatus,CoveragePct,LostMarks,Frames,Windows,MainMs,AsyncMs,ComputeMs','OK,100,0,2,1,10,3,6') |
    Set-Content "$dir\gpu-summary.csv"
@('Start,End,Frames,Main,Async,Compute','1767225600000,1767225600120,2,10,3,6') | Set-Content "$dir\gpu-windows.csv"
@('ClockDriftMs,NativePresents','0,2') | Set-Content "$dir\workload-summary.csv"
@('elapsed_us,utc_ms','0,1767225600000') | Set-Content "$out\native.csv"
$phases=@('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
  '120000,2,"compute 39f0e9aeb156a61c",4,1,4',
  '120000,2,"compute 39f0e9aeb156a61c direct 16x16x1",2,1,2',
  '120000,2,"between lists",3,1,3',
  '120000,2,"between lists: a submission sent and not begun, behind a wait for the copy queue",2,1,2',
  '120000,2,"unknown ""pass"", retained",1,1,1',
  '120000,2,"compute 8bbcbda6008eaa37 (compute queue)",3,1,3')
$phases | Set-Content "$out\native.phases.csv"
@('Segment,Program,Queue,Kind,Variant,Calls,TotalGroups,ZeroCalls,UnknownCalls,Overflow',
  'Manual01-10000,39f0e9aeb156a61c,Main,Direct,1,4,8,0,0,False',
  'Manual01-10000,39f0e9aeb156a61c,Main,Indirect,2,6,0,0,6,False',
  'Manual01-10000,0000000000000001,Async,Direct,1,2,,0,0,True',
  'Manual02-10000,39f0e9aeb156a61c,Main,Direct,1,99,99,0,0,False') | Set-Content "$out\test44-census.csv"
@('Segment,CommandStatus,RecordedSpanMs,UnknownCalls,OverflowRows','Manual01-10000,Partial,120,6,1') |
    Set-Content "$out\test44-census-health.csv"
@('Segment,Program,Samples,UnresolvedBindingsSamples,MeshRelatedEpochs','Manual01-10000,39f0e9aeb156a61c,8,4,2') |
    Set-Content "$out\test44-compute.csv"
@('Segment,Program,Queue,Kind,Samples,SameSample,ChangedSample,Status,Write,Width,Height',
  'Manual01-10000,39f0e9aeb156a61c,Main,Direct,5,2,1,Image,1,1920,1080',
  'Manual01-10000,39f0e9aeb156a61c,Main,Direct,2,0,0,UnknownSize,0,0,0',
  'Manual02-10000,39f0e9aeb156a61c,Main,Direct,8,0,0,Buffer,0,0,0') | Set-Content "$out\test44-compute-bindings.csv"
@('Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits',
  'Manual01-10000,39f0e9aeb156a61c,Main,Direct,ab,Async,MeshArgs,Arguments,OtherQueue,1,4',
  'Manual01-10000,39f0e9aeb156a61c,Main,Direct,ab,Main,Mesh,Overwrite,SameList,0,1',
  'Manual02-10000,39f0e9aeb156a61c,Main,Direct,ab,Main,Mesh,Read,SameList,0,9') | Set-Content "$out\test44-dependencies.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
$health=Import-Csv "$out\test44-timeline-health.csv"
if ($health.PresentStatus -ne 'Valid' -or $health.GpuStatus -ne 'Valid' -or $health.TimedQueuePrograms -ne 2 -or
    $health.CensusStatus -ne 'Partial' -or $health.CensusOverflowRows -ne 1 -or
    $health.CensusOnlyQueuePrograms -ne 1 -or $health.VerifiedComputePurposePct -ne '0') { throw "Timing health $health" }
$window=Import-Csv "$out\test44-phase-windows.csv"
if ($window.MainMs -ne 10 -or $window.ParallelQueueMs -ne 3 -or $window.ComputeMs -ne 6 -or $window.CopyWaitInsideGapMs -ne 2 -or
    $window.BetweenListsMs -ne 3 -or $window.UnclassifiedMs -ne 1 -or $window.ContextPresents -ne 2) { throw 'Wrong queue or gap accounting' }
$program=Import-Csv "$out\test44-compute-inventory.csv" | Where-Object Queue -eq Main
if ($program.BindingObservations -ne 7 -or $program.ResolvedViewObservations -ne 5 -or
    $program.MostFrequentRemainingIssue -ne 'UnknownSize' -or $program.PossibleMeshConsumers -ne 4 -or
    $program.OtherEpochConsumers -ne 4 -or $program.PossibleOverwrites -ne 1 -or
    $program.ArgumentOrCountReads -ne 4 -or $program.ScreenWriteObservations -ne 5 -or
    $program.MsPerTimedFrame -ne 6 -or $program.TotalGpuMs -ne 12 -or $program.CensusDirectCalls -ne 4 -or
    $program.TaggedDirectTotalMs -ne 4 -or $program.UnspecifiedKindTotalMs -ne 8 -or
    $program.CensusUnknownCalls -ne 6 -or $program.ResourceHint -ne 'Possible geometry link' -or $program.VerifiedPurpose -ne 'Unknown') {
    throw 'Program aggregation mixed segments, queue scopes or evidence'
}
$frames=@(Import-Csv "$out\test44-timeline.csv")
if ($frames.Count -ne 2 -or $frames[0].AppWithGpuMs -ne 4 -or $frames[0].PriorApiWithGpuMs -ne 6 -or
    $frames[1].GpuLifetimeOnlyMs -ne 100 -or $frames[1].BlockingDependency -ne 'Unverified' -or
    $frames[1].Cue -ne 'Submission wait observed') { throw 'Incorrect CPU/GPU overlap or false stall attribution' }
$groups=@(Import-Csv "$out\test44-frame-groups.csv")
if ($groups.Count -ne 22 -or $groups[0].ObservedMs -ne 120 -or $groups[2].MeanMs -ne 110 -or
    $groups[3].Frames -ne 1 -or $groups[4].Frames -ne 2) { throw 'Incorrect pacing group' }

# Compare two aligned windows. Draw labels are whole batches and unrelated
# queues or different stages must never be combined under the same pixel ID.
$savedSummary=Get-Content -LiteralPath "$dir\gpu-summary.csv"
$savedWindows=Get-Content -LiteralPath "$dir\gpu-windows.csv"
@($savedSummary[0],'OK,100,0,2,2,7,1,0') | Set-Content "$dir\gpu-summary.csv"
@($savedWindows[0],'1767225600000,1767225600010,1,4,1,0','1767225600010,1767225600120,1,10,1,0') |
    Set-Content "$dir\gpu-windows.csv"
@($phases[0],
  '10000,1,"draws: vertex 1111111111111111 + pixel 4a399c417a239bc8",1,1,1',
  '10000,1,"draws: sky [pixel 4a399c417a239bc8]",1,1,1',
  '10000,1,"draws: vertex 2222222222222222",1,1,1',
  '10000,1,"mesh raster: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",1,1,1',
  '10000,1,"draws: pixel 4a399c417a239bc8 (compute queue)",1,1,1',
  '120000,1,"draws: pixel 4a399c417a239bc8",5,1,5',
  '120000,1,"draws: pixel 4a399c417a239bc8 + pixel 2222222222222222",1,1,1',
  '120000,1,"mesh raster: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",3,1,3',
  '120000,1,"mesh compute: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",1,1,1',
  '120000,1,"draws: pixel 4a399c417a239bc8 (compute queue)",1,1,1') | Set-Content "$out\native.phases.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
$draws=@(Import-Csv "$out\test44-draw-budget.csv")
$ordinary=$draws | Where-Object { $_.Queue -eq 'Main' -and $_.Pixel -eq '4a399c417a239bc8' }
$raster=$draws | Where-Object Parent -eq 'Mesh raster'
$expand=$draws | Where-Object Parent -eq 'Mesh compute'
$main=Import-Csv "$out\test44-frame-budget.csv" | Where-Object Role -eq 'Main' | Measure-Object TotalMs -Sum
if ($draws.Count -ne 5 -or $main.Sum -ne 14 -or $ordinary.TotalMs -ne 7 -or $ordinary.MsPerTimedFrame -ne '3.5' -or
    $ordinary.DistinctLabels -ne 3 -or $ordinary.Attribution -ne 'Mixed batches' -or
    $ordinary.FastMs -ne 2 -or $ordinary.SlowMs -ne 5 -or $ordinary.SlowMinusFastMs -ne 3 -or
    ($draws | Where-Object Pixel -eq 'Unresolved').TotalMs -ne 2 -or ($draws | Where-Object Queue -eq 'Async').TotalMs -ne 2 -or
    $raster.Mesh -ne '45f081396c2c59ba' -or $raster.Pixel -ne '59b1ba494f18c894' -or
    $raster.TotalMs -ne 4 -or $raster.SlowMinusFastMs -ne 2 -or $expand.FastMs -ne '0' -or $expand.SlowMs -ne 1) {
    throw 'Incorrect pixel batch, mesh stage, queue separation or ranking'
}
@('ClockDriftMs,NativePresents','16,2') | Set-Content "$dir\workload-summary.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
if (Import-Csv "$out\test44-draw-budget.csv" | Where-Object { $_.SlowMs -or $_.FastMs }) {
    throw 'Drifted draw windows ranked'
}
$savedSummary | Set-Content "$dir\gpu-summary.csv"
$savedWindows | Set-Content "$dir\gpu-windows.csv"
@('ClockDriftMs,NativePresents','0,2') | Set-Content "$dir\workload-summary.csv"

# Recovery must invalidate a duplicated phase, a dropped phase and a bad timestamp.
@($phases + $phases[1]) | Set-Content "$out\native.phases.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
if ((Test-Path "$out\test44-frame-budget.csv") -or !(Test-Path "$out\test44-timeline.csv")) { throw 'Duplicate phase accepted or PM data lost' }
if (Test-Path "$out\test44-draw-budget.csv") { throw 'Stale draw budget retained' }
$phases[0..5] | Set-Content "$out\native.phases.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
if (Test-Path "$out\test44-phase-windows.csv") { throw 'Missing async phase accepted' }
$phases | Set-Content "$out\native.phases.csv"
@('ClockDriftMs,NativePresents','16,2') | Set-Content "$dir\workload-summary.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
if ((Import-Csv "$out\test44-phase-windows.csv").ContextPresents -ne 0) { throw 'Drifted window annotated on a frame' }
$present -replace '^10120,','10121,' | Set-Content "$out\continuous.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
if ((Test-Path "$out\test44-timeline.csv") -or !(Test-Path "$out\test44-frame-budget.csv")) { throw 'Misaligned QPC accepted or independent budget lost' }

# Without a timestamp the previous API is measured, while the gap is unknown.
@('Generation=44','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,Status,ManualEnded,ManualComplete,BenchmarkEligible,Rows','Manual01-10000,Clean,Complete,True,True,True,2') |
    Set-Content "$out\test44-capture.csv"
$present -replace ',10006,',',NA,' -replace ',10116,',',NA,' | Set-Content "$out\continuous.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
$health=Import-Csv "$out\test44-timeline-health.csv"
if ($health.GpuStatus -ne 'Disabled' -or $health.MissingGpuLifetimes -ne 2 -or $health.UnassignedTotalMs -ne 104 -or
    (Test-Path "$out\test44-compute-inventory.csv")) { throw 'Missing timestamps or clean data handled incorrectly' }
# One presentation spans the boundary. Overlapping GPU lifetimes must be
# unioned, and only 10 ms of that frame can be assigned to the first slice.
@($present[0],
  '19980,1,1,19976,4,6,10,4,40,40,39,1,40,10',
  '19990,1,1,19986,4,6,10,4,110,110,109,1,110,10',
  '20100,1,1,20096,4,6,110,4,10,10,10,0,10,110') | Set-Content "$out\continuous.csv"
& "$PSScriptRoot\Timeline.ps1" -Output $out
$slices=@(Import-Csv "$out\test44-frame-groups.csv" | Where-Object Group -eq TenSeconds)
if ($slices[0].SliceCoverageMs -ne 20 -or $slices[1].SliceCoverageMs -ne 100 -or
    $slices[0].SliceGpuLifetimeMs -ne 20 -or $slices[1].SliceCpuGpuOverlapMs -ne 4 -or
    $slices[1].ObservedMs -ne 110 -or $slices[1].SliceUnassignedMs -ne 0) { throw 'Wrong ten-second partition' }
Write-Host 'Verified Test 44 exact timing windows, compute inventory, parallel queues, nested waits, overlap, gaps and recovery.'
