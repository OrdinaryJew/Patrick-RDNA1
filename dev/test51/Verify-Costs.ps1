param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test51 *') { throw 'Expected isolated fixture' }
$out="$Root\program costs"
$dir="$out\Manual01-42"
[void][IO.Directory]::CreateDirectory($dir)
@('Generation=51','ProfileGpu=True','CaptureMode=Diagnostic','Rendering51=Candidate','FullRate=True','ShadowCuts=False') |
    Set-Content "$out\active-profile.txt"
@('Segment,Mode,Status,ManualComplete,BenchmarkEligible','Manual01-42,Diagnostic,Complete,True,True') |
    Set-Content "$out\test51-capture.csv"
@('Frames,Windows,TimingStatus,CoveragePct,LostMarks','70,2,OK,96.1,0') | Set-Content "$dir\gpu-summary.csv"
@('End,Frames','15000,50','20000,20') | Set-Content "$dir\gpu-windows.csv"
@('elapsed_us,utc_ms','250000,10250') | Set-Content "$out\native.csv"
@('Stage,Program,Selected','Compute,39f0e9aeb156a61c,True') | Set-Content "$out\test51-kernel-details.csv"
@('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
  '100000,30,"compute 39f0e9aeb156a61c",99,1,4',
  '5000000,50,"compute 39f0e9aeb156a61c",3,1,4',
  '5000000,50,"compute 39f0e9aeb156a61c direct 2040x1x1",1,1,1',
  '5000000,50,"mesh raster: [mesh 45f081396c2c59ba, pixel 59b1ba494f18c894]",2,1,2',
  '5000000,50,"between lists",77,2,8',
  '10000000,20,"compute 39f0e9aeb156a61c",4,1,4',
  '10000000,20,"draws: vertex 58d926085fca4999 + pixel edc1cad8ffb79bc9",3,1,3') |
    Set-Content "$out\native.phases.csv" -Encoding UTF8
@('Segment,Epoch,Program,Indirect,CountGated,GroupThreads,Invocations',
  '42,1,39f0e9aeb156a61c,1,1,32,0','42,2,39f0e9aeb156a61c,1,1,32,512',
  '41,2,39f0e9aeb156a61c,1,1,32,4096','42,3,39f0e9aeb156a61c,1,1,32,broken') |
    Set-Content "$out\patrick-dispatch36.txt"
& "$PSScriptRoot\Costs.ps1" -Output $out
$timed=@(Import-Csv "$out\test51-costs.csv")
$samples=@(Import-Csv "$out\test51-dispatch.csv")
if ($timed.Count -ne 3 -or [double]$timed[0].MeanMs -ne 4 -or $timed[0].CompilerTarget -ne 'True' -or
    $timed[0].SelectionObserved -ne 'True' -or $timed[0].DispatchSamples -ne '2' -or
    $timed[1].Category -ne 'MeshRaster' -or [double]$timed[1].MeanMs -ne 1.42857 -or
    $timed[2].Category -ne 'Draw' -or $samples.Count -ne 1 -or $samples[0].Zero -ne '1' -or
    [double]$samples[0].MeanInvocations -ne 256) { throw 'Test 51 phase or dispatch attribution failed.' }
@('End,Frames','15000,50','20002,20') | Set-Content "$dir\gpu-windows.csv"
& "$PSScriptRoot\Costs.ps1" -Output $out
if (Test-Path "$out\test51-costs.csv") { throw 'Incomplete GPU match was scored.' }
'CaptureMode=Clean' | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Costs.ps1" -Output $out
if (Test-Path "$out\test51-dispatch.csv") { throw 'Leaked samples into a clean drive.' }
