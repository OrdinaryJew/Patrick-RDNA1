param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute trial 40'
[void][IO.Directory]::CreateDirectory($out)
$meta="$out\active-profile.txt"
$raw="$out\patrick-kernel36.txt"
$compile="$out\patrick-compute40.txt"
$inventory="$out\test61-compute-inventory.csv"
$prefix="$out\test61-specialization"
$build='a'*40
$settings=@('Generation=61','Rendering61=Candidate',"Native=$build",'Compute40=Candidate','CaptureMode=Diagnostic','ProfileGpu=True')
$settings | Set-Content -LiteralPath $meta
$x='39f0e9aeb156a61c'
$y='8bbcbda6008eaa37'
$z='34fb51b8a0312e82'
$header='Program,Stage,Variant,Selected,Bytes,Body,RootSrvs,RootUavs,RootCbvs,Samplers'
$rows=@($header,"$x,Compute,2,true,86496,aeee7612a05f3823,2,0,0,2",
    "$x,Compute,2,false,86496,deee7612a05f3823,2,0,0,2",
    "$x,Compute,1,true,86496,deee7612a05f3823,2,0,0,2",
    "$y,Compute,0,true,59296,14c4ad122b71c1f3,7,0,5,8")
$rows | Set-Content -LiteralPath $raw
$ir="Patrick compute40 shader=$x wave=32 legacy=20 shared=3 folded=7 clamps=2 fixups=3 matched=1 divisions=2 dxil_bytes=86420"
$delta="Patrick body40 shader=$x control_bytes=86496 trial_bytes=86420 identical=false"
$same="Patrick body40 shader=$y control_bytes=59296 trial_bytes=59296 identical=true"
@("Build=$build",$same,$ir,$delta) | Set-Content -LiteralPath $compile
$times=@('Segment,Queue,Program,Timed,TimedFrames,MsPerTimedFrame,CensusDirectCalls,CensusIndirectCalls',
    "Manual01-123,Main,$x,True,2345,6.5,2378,0","Manual01-123,Async,$x,True,2200,0.32,2,0",
    "Manual01-123,Main,$z,True,2345,0.65,2378,0","Manual01-123,Main,$y,False,2345,,,")
$times | Set-Content -LiteralPath $inventory
& "$PSScriptRoot\KernelDetails.ps1" -Output $out
& "$PSScriptRoot\Compute40.ps1" -Output $out
$health=Import-Csv -LiteralPath "$prefix-health.csv"
$variants=@(Import-Csv -LiteralPath "$prefix-variants.csv")
$programs=@(Import-Csv -LiteralPath "$prefix-programs.csv")
$cost=@(Import-Csv -LiteralPath "$prefix-cost.csv")
$events=@(Import-Csv -LiteralPath "$prefix-compiler.csv")
if ($health.RuntimeStatus -ne 'Observed' -or $health.PreloadStatus -ne 'Observed' -or
    $health.DifferentFromT38 -ne '1' -or $health.SameAsT38 -ne '1' -or $health.NoT38Match -ne '1' -or
    $health.ChangedBodies -ne '1' -or $health.IdenticalBodies -ne '1' -or $health.IRRows -ne '1' -or
    $health.SelectedPrograms -ne '2' -or $health.FallbackRows -ne '1' -or $health.TimedPrograms -ne '2' -or
    $health.TimedWithoutSelection -ne '1' -or $programs.Count -ne 8 -or $programs[0].ChangedBodies -ne '1' -or
    $programs[1].IdenticalBodies -ne '1' -or $programs[0].DifferentFromT38 -ne '1' -or
    $health.ProgramsWithMatches -ne '1' -or $health.ProgramsWithDivisions -ne '1' -or
    $health.ProgramsWithClamps -ne '1' -or $health.ProgramsWithGuards -ne '1' -or
    $health.DifferentFromT39 -ne '2' -or $health.NoT39Match -ne '1' -or
    $events[1].folded -ne '7' -or $programs[0].PeakDivisions -ne '2' -or
    $programs[0].SmallerBodies -ne '1' -or $events[2].DeltaBytes -ne '-76' -or $cost.Count -ne 3 -or $cost[0].SelectedRows -ne '2' -or
    ($variants.VersusT38 -join '/') -ne 'Different/Fallback/Unknown/Same') {
    throw 'Mixed variants, lost evidence, cross-queue aggregation or timing duplicated per variant.'
}
# Repeated preload work must not inflate affected program or queue counts.
@("Build=$build",$ir,$ir,$delta,$same) | Set-Content -LiteralPath $compile
& "$PSScriptRoot\Compute40.ps1" -Output $out
$health=Import-Csv -LiteralPath "$prefix-health.csv"
$programs=@(Import-Csv -LiteralPath "$prefix-programs.csv")
if ($health.IRRows -ne '2' -or $health.ProgramsWithDivisions -ne '1' -or
    $programs[0].PeakDivisions -ne '2' -or $programs[0].TimedQueueSegments -ne '2') {
    throw 'Repeated translation counted as another dispatch.'
}
foreach ($bad in @($ir.Replace('legacy=20','legacy=4'),$ir.Replace('fixups=3','fixups=1'),
       $ir.Replace('matched=1','matched=0'),$ir.Replace('clamps=2','clamps=-1'),
       $ir.Replace('wave=32','wave=64'),$same.Replace('trial_bytes=59296','trial_bytes=59297'),
       $ir.Replace($x,'0000000000000000'))) {
    @("Build=$build",$delta,$bad) | Set-Content -LiteralPath $compile
    & "$PSScriptRoot\Compute40.ps1" -Output $out
    $health=Import-Csv -LiteralPath "$prefix-health.csv"
    if ($health.PreloadStatus -ne 'Rejected' -or $health.TimedPrograms -ne '2' -or
        $health.SelectedPrograms -ne '2' -or [IO.File]::Exists("$prefix-compiler.csv")) {
        throw 'Bad compiler evidence retained or unrelated evidence lost.'
    }
}
@(('Build='+('b'*40)),$ir) | Set-Content -LiteralPath $compile
$times+$times[1] | Set-Content -LiteralPath $inventory
& "$PSScriptRoot\Compute40.ps1" -Output $out
$health=Import-Csv -LiteralPath "$prefix-health.csv"
if ($health.PreloadStatus -ne 'Rejected' -or $health.TimingStatus -ne 'Rejected' -or
    [IO.File]::Exists("$prefix-cost.csv")) { throw 'Stale compiler build or duplicate cost accepted.' }
[IO.File]::Delete($compile)
$times | Set-Content -LiteralPath $inventory
$settings -replace 'Compute40=Candidate','Compute40=Control' -replace 'Diagnostic','Clean' | Set-Content -LiteralPath $meta
& "$PSScriptRoot\Compute40.ps1" -Output $out
$health=Import-Csv -LiteralPath "$prefix-health.csv"
if ($health.Compute40 -ne 'Control' -or $health.TimingStatus -ne 'Unavailable' -or
    $health.PreloadStatus -ne 'Unavailable' -or $health.SelectedPrograms -ne '2') { throw 'Clean warm control attribution failed.' }
$rows+$rows[1] | Set-Content -LiteralPath $raw
@("Build=$build",$ir) | Set-Content -LiteralPath $compile
& "$PSScriptRoot\KernelDetails.ps1" -Output $out
& "$PSScriptRoot\Compute40.ps1" -Output $out
$health=Import-Csv -LiteralPath "$prefix-health.csv"
if ($health.RuntimeStatus -ne 'Rejected' -or $health.PreloadStatus -ne 'Observed' -or
    $health.SelectedPrograms -ne '0' -or [IO.File]::Exists("$prefix-variants.csv")) {
    throw 'Duplicate kernel receipt accepted or independent preload evidence lost.'
}
'Generation=38' | Set-Content -LiteralPath $meta
& "$PSScriptRoot\Compute40.ps1" -Output $out
if (@(Get-ChildItem -LiteralPath $out -Filter 'test61-specialization-*.csv').Count) { throw 'Stale trial reports retained.' }
