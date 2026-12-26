param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'compute25'
$dir=Join-Path $folder 'Manual01-123'
[void][IO.Directory]::CreateDirectory($dir)
$path=Join-Path $folder 'patrick-compute24.txt'
$out=Join-Path $folder 'test27-compute.csv'
$summary=Join-Path $folder 'test27-compute-summary.csv'
$inputs=Join-Path $folder 'patrick-inputs25.txt'
$details=Join-Path $folder 'test27-compute-inputs.csv'
if ([IO.File]::Exists($inputs)) { Remove-Item -LiteralPath $inputs -Force }
$run=Join-Path $PSScriptRoot 'Compute.ps1'
@('Generation=27','ProfileGpu=True','CoarseGpu=False','CaptureMode=Diagnostic') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete','Manual01-123,Diagnostic,True,True') | Set-Content "$folder\test27-capture.csv"
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$dir\capture-clock.txt"
@('Windows,Frames,TimingStatus,ComputeMs,LostMarks,CoveragePct','34,2000,OK,11.00001,0,98.69') |
    Set-Content "$dir\gpu-summary.csv"
$a='39f0e9aeb156a61c'; $b='8bbcbda6008eaa37'; $c='2dc364df5d3278b8'; $d='123456789abcdef0'
$zero='0000000000000000'
$costs=@('Program,Frames,Windows,TimingStatus,MeanMs',"$a,2000,34,OK,7.25","$b,2000,34,OK,3.75","$c,2000,34,OK,1E-05")
$costs | Set-Content "$dir\compute-sensitivity.csv"
$screen="$a,0,240,135,1,8,8,1,0,1,320,1,1,0,0,1,1,1920,1080,0,0,$b,$zero,$d,$zero,0,2,0,0,0,0,0,0,0,0,0,0,4,1,1,0"
$buffer="$b,1,0,0,0,64,1,1,25,1,512,0,0,2,2048,0,0,0,0,1,1,$zero,$d,$zero,$d,820,0,1,1,0,2,0,1,1,0,0,0,4,1,1,0"
$header='Segment,Epoch,UtcMs,Program,Indirect,X,Y,Z,Tx,Ty,Tz,Maximum,ReadBuffers,MaxReadBytes,ReadImages,ScreenReads,WriteBuffers,MaxWriteBytes,WriteImages,ScreenWrites,Width,Height,Unknown,Special,ComputeLink,MeshLink,PixelLink,ArgsLink,BufferOverlapBytes,ImageMatches,PriorWrites,LaterWrite,RangeLimit,BindingRepeat,UnknownSize,UnknownTable,ArgumentState,HintX,HintY,HintZ,Omitted,Dropped,Hot,InputEvidence'
@($header,
    "123,11,1767225600000,$screen","123,11,1767225600000,$buffer",
    "123,75,1767225606000,$buffer","123,75,1767225606000,$d,0,4,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,$zero,$zero,$zero,$zero,0,0,0,0,0,0,1,0,0,0,0,0,4,1,0,0",
    "123,139,1767225780000,$screen","124,139,1767225612000,$buffer",'torn') | Set-Content $path -Encoding Ascii
& $run -Output $folder
$totals=Import-Csv -LiteralPath $summary
$rank=@(Import-Csv -LiteralPath $out)
$writerPath=Join-Path $folder 'test27-writers.csv'
$writers=@(Import-Csv -LiteralPath $writerPath)
if ($writers.Count -ne 2 -or $writers[0].Reader -ne 'DispatchX' -or $writers[1].Reader -ne 'MeshInput' -or
    $writers[0].Epochs -ne '2' -or $writers[0].Mesh -ne $d -or $writers[0].Program -ne $b -or
    $writers[0].AuthorizesReplay -ne 'False' -or $writers[1].LaterWrites -ne '2') { throw 'Mesh writer aliases misattributed.' }
if ($rank.Count -ne 4 -or $rank[0].Program -ne $a -or $rank[0].Samples -ne '1' -or
    $rank[0].DirectGroupsExample -ne '240x135x1' -or $rank[0].ThreadsExample -ne '8x8x1' -or
    $rank[0].LargestOutputImage -ne '1920x1080' -or $rank[0].PixelExample -ne $d -or $rank[0].ComputeExample -ne $b -or
    $rank[1].DirectGroupsExample -or $rank[1].IndirectMaxLimit -ne '25' -or $rank[1].MaxWriteBytes -ne '2048' -or
    $rank[1].UnresolvedBindingsSamples -ne '2' -or $rank[1].MeshExample -ne $d -or $rank[1].MeshArgsExample -ne $d -or
    $rank[2].Observation -ne 'No sample' -or $rank[3].WholeProgramMs -or $rank[3].Observation -ne 'Unresolved output') {
    throw 'Compute program ordering, binding evidence, missing observation or indirect bounds mismatch.'
}
if ($totals.Samples -ne '4' -or $totals.Epochs -ne '2' -or $totals.RejectedRows -ne '1' -or
    [double]$totals.SampledProgramsMs -ne 11 -or $totals.UntimedPrograms -ne '1' -or
    [double]$totals.MeshAliasProgramsMs -ne 3.75 -or [double]$totals.MultiEpochMeshAliasProgramsMs -ne 3.75 -or
    $rank[0].CoarseImageOverlapSamples -ne '1' -or $rank[1].MaxSummedBufferOverlapBytes -ne '820' -or
    $rank[1].UpstreamWriteSamples -ne '2' -or $rank[1].LaterWriteSamples -ne '2' -or
    $rank[1].UnknownTableSamples -ne '2' -or $rank[3].UnsizedRootSamples -ne '1' -or
    $totals.ThinnedRows -ne '8' -or $totals.HotSamples -ne '3' -or $totals.DroppedEventsThroughLastSample -ne '1' -or
    [double]$totals.ScreenOutputProgramsMs -ne 7.25) { throw 'Compute coverage, segment filter or cost overlap error.' }
# Indirect hints must stay separate from direct groups. Check all six
# sampling windows and compare small CPU buffer inputs across epochs.
$hint="$b,1,0,0,0,64,1,1,1,1,12,0,0,1,512,0,0,0,0,0,0,$zero,$zero,$zero,$zero,0,0,0,0,0,0,0,0,3,1000,12,1,0,0,1,0"
$direct="$a,0,4,1,1,8,1,1,0,1,128,0,0,1,512,0,0,0,0,0,0,$zero,$zero,$zero,$zero,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1"
$rows=@($header,"123,11,1767225600000,$direct,3","123,43,1767225630000,$direct,4",
    "123,75,1767225660000,$direct,4","123,107,1767225690000,$hint",
    "123,139,1767225720000,$hint","123,171,1767225779999,$hint",
    "123,203,1767225780000,$direct,5","123,203,1767225779999,$($hint.Replace('3,1000,12,1','3,65536,12,1'))",
    "123,203,1767225779999,$($hint.Replace('3,1000,12,1','2,1000,12,1'))",
    "123,203,1767225779999,$($hint.Substring(0,$hint.Length-1))4")
$rows | Set-Content $path -Encoding Ascii
$slotHeader='Segment,Epoch,UtcMs,Program,Indirect,Kind,Slot,Dword,Resource,Bytes,Width,Height,FirstMip,Binding,Probe,Content,Neighbor,Links,OverlapBytes'
$slots=@($slotHeader,
    "123,203,1767225780000,$a,0,SRV,2,8,Buffer,128,0,0,99,1,Whole,2,$zero,0,0",
    "123,11,1767225600000,$a,0,SRV,2,8,Buffer,128,0,0,99,0,Whole,0,$zero,0,0",
    "123,43,1767225630000,$a,0,SRV,2,8,Buffer,128,0,0,99,1,Whole,1,$zero,0,0",
    "123,75,1767225660000,$a,0,SRV,2,8,Buffer,128,0,0,99,1,Whole,1,$zero,0,0",
    "123,11,1767225600000,$a,0,Constants,1,0,Root,0,0,0,99,0,Constants,0,$zero,0,0",
    "123,43,1767225630000,$a,0,Constants,1,0,Root,0,0,0,99,0,Constants,2,$zero,0,0",
    "123,107,1767225690000,$b,1,Arguments,0,0,Buffer,12,0,0,99,0,Pending,0,$a,1,12",
    "123,139,1767225720000,$b,1,SRV,3,8,Image,0,960,540,1,1,Texture,0,$zero,0,0",
    "123,139,1767225720000,$b,1,Special,0,0,Memory,0,0,0,99,0,Unknown,0,$zero,0,0",
    "123,171,1767225779999,$b,1,UAV,1,0,Buffer,512,0,0,99,0,Output,0,$c,1,100")
$slots | Set-Content $inputs -Encoding Ascii
& $run -Output $folder
if (Test-Path $writerPath) { throw 'Stale downstream mesh aliases retained.' }
$totals=Import-Csv -LiteralPath $summary
$rank=@(Import-Csv -LiteralPath $out)
if ($totals.Samples -ne '6' -or $totals.Sampled30sPeriods -ne '6' -or $totals.LastSampleMs -ne '179999' -or
    $totals.RejectedRows -ne '3' -or $totals.SameObservedInputs -ne '2' -or $totals.ChangedObservedInputs -ne '0' -or
    $rank[0].FollowUp -ne 'Candidate for CPU reference comparison only' -or $rank[1].DirectGroupsExample -or
    $rank[1].CpuHintExample -ne '1000x12x1' -or $rank[1].CpuIndirectHints -ne '3') {
    throw 'Observed inputs, 180-second coverage or CPU-side dimension hints were misclassified.'
}
$evidence=@(Import-Csv -LiteralPath $details)
$argument=$evidence | Where-Object Kind -eq 'Arguments'
$image=$evidence | Where-Object Resources -eq 'Image'
$write=$evidence | Where-Object Kind -eq 'UAV'
if ($totals.InputSlots -ne '6' -or $totals.RejectedInputs -ne '0' -or $totals.OutsideWindowInputs -ne '1' -or $totals.VaryingInputs -ne '1' -or
    $totals.StableReadCandidates -ne '1' -or $argument.WriteHazards -ne '1' -or
    $argument.AliasRole -ne 'Prior writer' -or $argument.NeighborExamples -ne $a -or
    $image.ScreenOrHalfMipSamples -ne '1' -or $image.ExtentExamples -ne '960x540 mip 1' -or
    $write.AliasRole -ne 'Later reader' -or $write.MaxSummedByteOverlap -ne '100') {
    throw 'Hot program input evidence, mip extent or alias direction was misreported.'
}
$rows[3]="123,75,1767225660000,$direct,5"
$rows | Set-Content $path -Encoding Ascii
& $run -Output $folder
$rank=@(Import-Csv -LiteralPath $out)
if ($rank[0].ChangedObservedInputs -ne '1' -or $rank[0].FollowUp -notlike 'Observed inputs vary*') {
    throw 'Changed input bytes incorrectly counted as reusable.'
}
# A partial observation, an image pretending to be CPU data and a sample
# from a different dispatch must never qualify for a reference run.
@($slotHeader,
    "123,11,1767225600000,$a,0,SRV,2,8,Buffer,4096,0,0,99,1,Windows,1,$zero,0,0",
    "123,43,1767225630000,$a,0,SRV,2,8,Image,0,960,540,1,1,Whole,1,$zero,0,0",
    "123,43,1767225630001,$a,0,SRV,2,8,Buffer,4096,0,0,99,1,Windows,1,$zero,0,0",
    'torn') | Set-Content $inputs -Encoding Ascii
& $run -Output $folder
$totals=Import-Csv -LiteralPath $summary
if ($totals.RejectedInputs -ne '3' -or $totals.StableReadCandidates -ne '0' -or
    (Import-Csv -LiteralPath $details).PartialReads -ne '1') { throw 'Invalid or partial inputs promoted.' }

# Every watched program can fail its input read for an independent reason.
# Keep the reason observable while excluding these records from reuse.
$programs=$a,$b,$c,'df11dcd012cd7382','776d835da5ffa646'
$reasons='HeapFeed','ShadowOwned','UnmappedPiece','RegionOwned','ReadFailed'
$header | Set-Content $path -Encoding Ascii
$slotHeader | Set-Content $inputs -Encoding Ascii
for ($i=0;$i -lt $programs.Count;$i++) {
    $program=$programs[$i]
    "123,11,1767225600000,$($direct.Replace($a,$program)),0" | Add-Content $path -Encoding Ascii
    "123,11,1767225600000,$program,0,SRV,2,8,Buffer,128,0,0,99,0,$($reasons[$i]),0,$zero,0,0" |
        Add-Content $inputs -Encoding Ascii
}
# An unsupported program and a blocked read claiming identical content.
"123,11,1767225600000,$d,0,SRV,2,8,Buffer,128,0,0,99,0,ReadFailed,0,$zero,0,0" |
    Add-Content $inputs -Encoding Ascii
"123,11,1767225600000,$a,0,SRV,2,9,Buffer,128,0,0,99,0,ShadowOwned,1,$zero,0,0" |
    Add-Content $inputs -Encoding Ascii
& $run -Output $folder
$evidence=@(Import-Csv -LiteralPath $details)
$totals=Import-Csv -LiteralPath $summary
if ($totals.RejectedInputs -ne '2' -or $totals.StableReadCandidates -ne '0' -or $evidence.Count -ne 5) {
    throw 'Input ownership, invalid slot, or newly watched program was misclassified.'
}
for ($i=0;$i -lt $programs.Count;$i++) {
    $reason=$reasons[$i]
    $slot=@($evidence | Where-Object { $_.Program -ceq $programs[$i] })
    if ($slot.Count -ne 1 -or $slot[0].Observations -ne $reason -or $slot[0].Unavailable -ne '1' -or
        $slot[0].$reason -ne '1' -or $slot[0].WholeBufferReads -ne '0' -or $slot[0].PartialReads -ne '0') {
        throw "Lost input rejection reason $reason."
    }
}
$rows | Set-Content $path -Encoding Ascii
$slots | Set-Content $inputs -Encoding Ascii

# A second complete capture has its own timing join and clock.
$second="$folder\Manual02-456"
[void][IO.Directory]::CreateDirectory($second)
Copy-Item -LiteralPath "$dir\gpu-summary.csv","$dir\compute-sensitivity.csv" -Destination $second
@('Scene=Manual02','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:04:00Z',
    'CaptureEndUTC=2026-01-01T00:07:00Z') | Set-Content "$second\capture-clock.txt"
'Manual02-456,Diagnostic,True,True' | Add-Content "$folder\test27-capture.csv"
@("456,300,1767225840000,$direct,3","456,301,1767225600000,$direct,3") | Add-Content $path -Encoding Ascii
& $run -Output $folder
$totals=@(Import-Csv -LiteralPath $summary)
if ($totals.Count -ne 2 -or $totals[0].Samples -ne '6' -or $totals[1].Samples -ne '1' -or
    $totals[1].Segment -ne 'Manual02-456' -or $totals[1].InputSlots -ne '0') {
    throw 'Manual segments were dropped or contaminated by another time window.'
}
$costs[1] | Add-Content "$dir\compute-sensitivity.csv"
& $run -Output $folder
if ((Import-Csv -LiteralPath $summary).Segment -ne 'Manual02-456' -or (Test-Path $details)) {
    throw 'Duplicate timing retained stale compute alias evidence.'
}
$costs | Set-Content "$dir\compute-sensitivity.csv"
@('Generation=27','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
if ((Test-Path $out) -or (Test-Path $summary) -or (Test-Path $details)) { throw 'Clean drive reported compute dependencies.' }
Write-Host 'Test 27 verified per-drive compute aliases, slot changes, partial inputs, mip coverage and stale report removal.'
