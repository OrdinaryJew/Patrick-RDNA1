param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
$failures38=[Collections.Generic.List[string]]::new()
foreach ($case38 in 'KernelDetails','RasterDetails','ProofDetails','Costs','Roads','WordDetails','Compute37','Source37','ReplayDetails','Gates','Compute38','Timeline','Queues','Streaming','Descriptors','Compute40','Residency','Compact','Stalls','Rotation','RoadBuild','Surface42','Cleanup','Consumers41','Static41','Outcome42','Compute42','Prewarm42','Highlight42','Readiness','Direct','Transform','Compute44','Events45','Motion','Coverage','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Proof49','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Scene61','Targets55','Anchor56','Footprint57','Input57','Basis58','Fields59','Compute47','Compute48','Compute49','Compute50','Compute51') {
    try { & "$PSScriptRoot\Verify-$case38.ps1" -Root $Root }
    catch {
        $failures38.Add($case38)
        Write-Warning "$case38 failed. $($_.Exception.Message) $($_.InvocationInfo.PositionMessage) $($_.ScriptStackTrace)"
    }
}
& "$PSScriptRoot\Verify-AssetProof.ps1" -Root $Root
& "$PSScriptRoot\Verify-Reuse.ps1" -Root $Root
& "$PSScriptRoot\Verify-Catalog.ps1" -Root $Root
& "$PSScriptRoot\Verify-Objects.ps1" -Root $Root
& "$PSScriptRoot\Verify-Compute.ps1" -Root $Root
& "$PSScriptRoot\Verify-Masks.ps1" -Root $Root
& "$PSScriptRoot\Verify-Samples.ps1" -Root $Root
& "$PSScriptRoot\Verify-Raster.ps1" -Root $Root
& "$PSScriptRoot\Verify-Hybrid.ps1" -Root $Root
& "$PSScriptRoot\Verify-Bake.ps1" -Root $Root
& "$PSScriptRoot\Verify-Apply.ps1" -Root $Root
& "$PSScriptRoot\Verify-Discovery.ps1" -Root $Root
& "$PSScriptRoot\Verify-Resolution.ps1" -Root $Root
& "$PSScriptRoot\Verify-NaviReference.ps1" -Root $Root
& "$PSScriptRoot\Verify-Bindings.ps1" -Root $Root
& "$PSScriptRoot\Verify-Static.ps1" -Root $Root
& "$PSScriptRoot\Verify-Profile.ps1"
& "$PSScriptRoot\Verify-Geometry.ps1" -Root $Root
& "$PSScriptRoot\Verify-Render.ps1" -Root $Root
& "$PSScriptRoot\Verify-Engine.ps1" -Root $Root
& "$PSScriptRoot\Verify-Indirect.ps1" -Root $Root
& "$PSScriptRoot\Verify-Inputs.ps1" -Root $Root
& "$PSScriptRoot\Verify-Trace.ps1" -Root $Root
& "$PSScriptRoot\..\test19\Verify-Profile.ps1"
& "$PSScriptRoot\..\test19\Verify-Priority.ps1" -Generation 62
& "$PSScriptRoot\..\test17\Verify.ps1" -Root $Root -Generation 62
. "$PSScriptRoot\..\test16\Assets.ps1"
if ((Get-PatrickPairLimit 62) -ne 4508) { throw 'Test 62 catalog size changed' }
$out="$Root\draw-test"
$manual="$out\Manual01-20"
[void][IO.Directory]::CreateDirectory($manual)
@('Segment,BenchmarkEligible','Manual01-20,True') | Set-Content "$out\test62-capture.csv"
$file="$manual\bottleneck-windows.csv"
$draws="$out\test62-draws.csv"
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 62)
$w=[ordered]@{ Complete='True'; native_present_ok_delta=200 }
foreach ($key in $keys) { $w[$key+'_delta']=0 }
$w.assets20_draws_delta=100
$w.assets20_any_delta=80
$w.assets20_paired_delta=45
$w.assets20_compact_delta=55
$w.assets20_stores_delta=5
$w.assets20_indexed_reader_delta=50
$w.assets20_standard_reader_delta=12
$w.assets20_compact_reader_delta=3
$w.assets20_gpu_reader_delta=7
$w.assets20_gpu_compute_delta=11
$w.assets20_stable_joint_delta=15
$w.assets20_stable_direct_delta=15
$w.assets20_stable_indirect_delta=45
$w.pipeline20_hits_delta=2; $w.pipeline20_misses_delta=3
$w.mesh19_index_records_delta=20; $w.mesh19_index_dispatches_delta=7; $w.mesh19_dispatches_saved_delta=13
$w.assets20_direct_saved_bytes_delta=400MB
$ok=[pscustomobject]$w
$bad=$ok.PSObject.Copy(); $bad.Complete='False'
@($ok,$bad) | Export-Csv $file -NoTypeInformation
$profile62=@('Generation=62','Trial=PatrickUnified','Scene=Driving','CoarseGpu=False','FrameGeneration=Off',
    'ManualSeconds=180','LayoutsEnabled=True','TopologyRequested=False','ProfileGpu=True',
    'CaptureMode=Diagnostic','Rgp=False')
$profile62+'Navi62=False' | Set-Content "$out\active-profile.txt"
@('Segment,Complete,CaptureMode,ProfileGpu,Gaps','Manual01-20,True,Diagnostic,True,0') |
    Set-Content "$out\test62-peaks.csv"
$resolution62='Internal,Output,Matched,FirstInternal,FirstQueryPin'
$native62='1920x1080,1920x1080,True,1920x1080,True'
@($resolution62,$native62) | Set-Content "$out\resolution.csv"
'RequestedSeconds=180' | Set-Content "$manual\capture-clock.txt"
@('Checks','OK') | Set-Content "$manual\workload-summary.csv"
@('Frames,Windows,TimingStatus,MainMs,MeshMs,ComputeMs,CoveragePct,LostMarks',
    '2000,33,OK,85.0,20.0,40.0,95.25,0') | Set-Content "$manual\gpu-summary.csv"
@('Program,TimingStatus,Frames,Windows,ActiveWindows,MeanMs,SpansPerFrame,UsPerSpan',
    '39f0e9aeb156a61c,OK,2000,33,33,7.0,2.0,3500') | Set-Content "$manual\compute-sensitivity.csv"
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
$proof=Import-Csv $draws
if ($proof.WithGeneratedPct -ne 80 -or $proof.Paired -ne 45 -or $proof.ComputeCommands -ne 60 -or
    $proof.ReaderCommands -ne 65 -or $proof.WindowsUsed -ne 1 -or $proof.StableBindingPct -ne 25 -or
    $proof.ValidatorHitPct -ne 40 -or $proof.LogicalMiBPerPresent -ne 2 -or $proof.GpuReaderSpans -ne 7 -or
    $proof.Status -notlike '*completed GPU spans*') { throw "Command or timing accounting failed $proof" }
$comparison=Import-Csv "$out\test62-program-comparison.csv" | Where-Object Program -eq '39f0e9aeb156a61c'
if ($comparison.PSObject.Properties['T61MeanMs'] -or $comparison.Status -ne 'Descriptive only' -or
    [double]$comparison.DeltaMs -ne 0.09189 -or [double]$comparison.T62MeanMs -ne 7 -or
    [double]$comparison.T60MeanMs -ne 6.90811) { throw "Test 60 program reference failed $comparison" }
# Never calculate a native Test 60 delta for FSR, even if it fell back to
# native rendering. Missing profile data must also leave the delta blank.
foreach ($profileCase62 in 'FSR','Fallback','Unknown') {
    $profile62 | Set-Content "$out\active-profile.txt"
    if ($profileCase62 -ne 'Unknown') { 'Navi62=True' | Add-Content "$out\active-profile.txt" }
    $size62=if ($profileCase62 -eq 'FSR') { '1280x720,1920x1080,True,1280x720,True' } else { $native62 }
    @($resolution62,$size62) | Set-Content "$out\resolution.csv"
    & "$PSScriptRoot\Compare-Route.ps1" -Output $out
    $rows62=Import-Csv "$out\test62-program-comparison.csv"
    $comparison=$rows62 | Where-Object Program -eq '39f0e9aeb156a61c'
    if (($rows62 | Where-Object { $_.Status -ne 'Profile mismatch' -or ![string]::IsNullOrEmpty($_.DeltaMs) }) -or
        [double]$comparison.T60MeanMs -ne 6.90811 -or [double]$comparison.T62MeanMs -ne 7) {
        throw "Test 62 $profileCase62 results were scored against native Test 60 or lost the source readings."
    }
}
$profile62+'Navi62=False' | Set-Content "$out\active-profile.txt"
@($resolution62,$native62) | Set-Content "$out\resolution.csv"
@('Segment,BenchmarkEligible','Manual01-20,False') | Set-Content "$out\test62-capture.csv"
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
if (Test-Path "$out\test62-program-comparison.csv") { throw 'Interrupted run scored' }
if ((Import-Csv "$out\test62-execution.csv").GroupedIndexDispatchReductionPct -ne 65) { throw 'Lost grouping counters' }
@('Generation=62','ProfileGpu=False','CaptureMode=Clean','LayoutsEnabled=True') | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
$clean=Import-Csv $draws
if ($clean.StableBindingPct -or $clean.GpuComputeSpans -or $clean.Status -notlike '*timing off' -or
    (Test-Path "$out\test62-program-comparison.csv")) { throw 'GPU evidence claimed for Clean' }
$ok.assets20_paired_delta=0
$ok | Export-Csv $file -NoTypeInformation
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
if ((Import-Csv $draws).WithGeneratedPct) { throw 'Unbalanced counters were scored' }
$ok.assets20_paired_delta=$null
$ok | Export-Csv $file -NoTypeInformation
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
if ((Import-Csv $draws).Status -ne 'Missing draw counters') { throw 'Missing data became a result' }
@('Generation=62','ProfileGpu=False','CaptureMode=Clean','LayoutsEnabled=False') | Set-Content "$out\active-profile.txt"
foreach ($key in $keys) { $ok.($key+'_delta')=0 }
$ok.assets20_draws_delta=50
$ok | Export-Csv $file -NoTypeInformation
& "$PSScriptRoot\Compare-Route.ps1" -Output $out
if ((Import-Csv $draws).Status -ne 'Disabled by comparison') { throw 'Control drive mislabeled' }
Write-Host 'Test 62 asset usage, GPU attribution, disabled and missing counters, and reference comparisons passed.'
@('Generation=62','ProfileGpu=True','CoarseGpu=False','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,BenchmarkEligible','Manual01-20,True') | Set-Content "$out\test62-capture.csv"
@('Frames,Windows,TimingStatus,CoveragePct,LostMarks','1200,16,OK,96,0') | Set-Content "$manual\gpu-summary.csv"
@('Frames,Main,Compute,MeshCS,Raster,Compact,Prepare,Draws,Ambient,Gaps'
    foreach ($i in 1..8) { '50,80,40,7,12,3,1,12,1,4'; '100,90,42,9,14,3,1,16,1,4' }
) | Set-Content "$manual\gpu-windows.csv"
& "$PSScriptRoot\Pressure.ps1" -Output $out
$pressure=Import-Csv "$out\test62-pressure.csv" | Where-Object Category -eq 'Draws'
if ($pressure.FastFrames -ne '400' -or $pressure.SlowFrames -ne '800' -or
    $pressure.DeltaMs -ne '4' -or $pressure.ShareOfSpreadPct -ne '40') { throw 'Diagnostic spread misattributed' }
@('Frames,Windows,TimingStatus,CoveragePct,LostMarks','1200,16,OK,89,0') | Set-Content "$manual\gpu-summary.csv"
& "$PSScriptRoot\Pressure.ps1" -Output $out
if (Test-Path "$out\test62-pressure.csv") { throw 'Incomplete GPU window comparison survived rerun' }
Write-Host 'Test 62 verified fast and slow GPU window comparison.'
if ($failures38.Count) { throw "Test 62 fixtures failed in $($failures38 -join ', ')" }
