param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'compute23'
$dir=Join-Path $folder 'Manual01-123'
[void][IO.Directory]::CreateDirectory($dir)
$path=Join-Path $folder 'patrick-compute23.txt'
$out=Join-Path $folder 'test23-compute.csv'
$summary=Join-Path $folder 'test23-compute-summary.csv'
$run=Join-Path $PSScriptRoot 'Compute.ps1'
@('Generation=23','ProfileGpu=True','CoarseGpu=False','CaptureMode=Diagnostic') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete','Manual01-123,Diagnostic,True,True') | Set-Content "$folder\test23-capture.csv"
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$dir\capture-clock.txt"
@('Windows,Frames,TimingStatus,ComputeMs,LostMarks,CoveragePct','34,2000,OK,11.00001,0,98.69') |
    Set-Content "$dir\gpu-summary.csv"
$a='39f0e9aeb156a61c'; $b='8bbcbda6008eaa37'; $c='2dc364df5d3278b8'; $d='123456789abcdef0'
$zero='0000000000000000'
$costs=@('Program,Frames,Windows,TimingStatus,MeanMs',"$a,2000,34,OK,7.25","$b,2000,34,OK,3.75","$c,2000,34,OK,1E-05")
$costs | Set-Content "$dir\compute-sensitivity.csv"
$screen="$a,0,240,135,1,8,8,1,0,1,320,1,1,0,0,1,1,1920,1080,0,0,$b,$zero,$d,$zero"
$buffer="$b,1,0,0,0,64,1,1,25,1,512,0,0,2,2048,0,0,0,0,1,1,$zero,$d,$zero,$d"
@('Segment,Epoch,UtcMs,Program,Indirect,X,Y,Z,Tx,Ty,Tz,Maximum,ReadBuffers,MaxReadBytes,ReadImages,ScreenReads,WriteBuffers,MaxWriteBytes,WriteImages,ScreenWrites,Width,Height,Unknown,Special,ComputeLink,MeshLink,PixelLink,ArgsLink',
    "123,11,1767225600000,$screen","123,11,1767225600000,$buffer",
    "123,75,1767225606000,$buffer","123,75,1767225606000,$d,0,4,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,$zero,$zero,$zero,$zero",
    "123,139,1767225780000,$screen","124,139,1767225612000,$buffer",'torn') | Set-Content $path -Encoding Ascii
& $run -Output $folder
$totals=Import-Csv -LiteralPath $summary
$rank=@(Import-Csv -LiteralPath $out)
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
    [double]$totals.ScreenOutputProgramsMs -ne 7.25) { throw 'Compute coverage, segment filter or cost overlap error.' }
$costs[1] | Add-Content "$dir\compute-sensitivity.csv"
& $run -Output $folder
if ((Test-Path $out) -or (Test-Path $summary)) { throw 'Duplicate timing retained stale compute alias evidence.' }
$costs | Set-Content "$dir\compute-sensitivity.csv"
@('Generation=23','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
if ((Test-Path $out) -or (Test-Path $summary)) { throw 'Clean drive reported compute dependencies.' }
Write-Host 'Test 23 compute aliases, timing coverage, indirect shapes and stale input rejection verified.'
