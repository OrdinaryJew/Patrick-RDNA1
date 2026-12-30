param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute flow'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-compute51.txt'
$dest=Join-Path $out 'test61-compute-flow.csv'
$feedbackFile=Join-Path $out 'test61-compute-feedback.csv'
$profile=Join-Path $out 'active-profile.txt'
$check=Join-Path $PSScriptRoot 'Compute51.ps1'
@('Generation=61','Rendering61=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status','Manual01-72,Diagnostic,True,True,True,Complete') | Set-Content "$out\test61-capture.csv"
$header='Segment,Epoch,Program,Ordinal,Role,Slot,Dword,Bytes,Access,Scope,Producer,FromEpoch,FromOrdinal,FromSlot,FromDword,FromBytes,Offset,FromAccess,Unknown,Special,Loss'
$base='72,75,39f0e9aeb156a61c,7,UAV,1,80,97920,19,Absent,0000000000000000,0,0,0,0,0,0,16,1,1,0'
$next='72,76,39f0e9aeb156a61c,81,Read,1,40,97920,17,Adjacent,39f0e9aeb156a61c,75,7,1,80,97920,0,19,1,1,0'
$middle='72,75,cb6adcc6da2613ff,9,Read,1,32,97920,1,SameList,39f0e9aeb156a61c,75,7,1,80,97920,0,19,1,1,0'
$later='72,75,f22a76fcb967ee59,19,Read,1,56,97920,1,SameList,39f0e9aeb156a61c,75,7,1,80,97920,0,19,1,1,0'
$prepare='72,75,2809db6c31de483d,11,UAV,1,0,1024,2,Absent,0000000000000000,0,0,0,0,0,0,16,0,0,0'
$argument='72,75,f22a76fcb967ee59,19,Args,0,0,12,0,OtherList,2809db6c31de483d,75,11,1,0,1024,64,2,0,0,0'
@($header,$base,$middle,$prepare,$later,$argument,$next) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$linked=@(Import-Csv $feedbackFile)
$flows=@(Import-Csv $dest)
if ($linked.Count -ne 2 -or $flows.Count -ne 6 -or $linked[0].SourceWrite -ne 'True' -or
    $linked[0].SameList -ne '2' -or $linked[0].Adjacent -ne '1' -or $linked[0].EntireRange -ne '3' -or
    $linked[0].ReadMasks -ne '3' -or $linked[0].NextMainRead -ne '1' -or $linked[0].ToIndirect -ne '1' -or
    $linked[0].ToMiddle -ne '1' -or $linked[0].UnknownOps -ne '3' -or $linked[0].ContentsVerified -ne 'False' -or
    $linked[1].OtherList -ne '1' -or $linked[1].ArgumentRanges -ne '1' -or $linked[1].EntireRange -ne '0' -or
    $linked[1].RemovalProven -ne 'False' -or $linked[1].SavedMs) { throw 'Feedback intervals or instruction classes' }

foreach ($changed in $next.Replace(',75,7,1,',',75,6,1,'),$next.Replace(',0,19,1,1,0',',0,18,1,1,0'),($next -replace ',0$',',1')) {
    @($header,$base,$changed) | Set-Content $raw -Encoding ASCII
    & $check -Output $out
    if (!(Test-Path $dest) -or (Test-Path $feedbackFile)) { throw 'Different producer, mask or event loss joined' }
}
@($header,$base,$base,$next) | Set-Content $raw -Encoding ASCII
& $check -Output $out
if (Test-Path $feedbackFile) { throw 'Ambiguous producer accepted' }
foreach ($bad in $argument.Replace('1024,64','72,64'),$next.Replace(',75,7,1,',',76,7,1,'),$next.Replace('81,Read','7,Read'),($next+'x')) {
    @($header,$base,$bad) | Set-Content $raw -Encoding ASCII
    & $check -Output $out
    if ((Test-Path $dest) -or (Test-Path $feedbackFile)) { throw 'Malformed compute evidence accepted' }
}
@($header,$base,$next) | Set-Content $raw -Encoding ASCII
@('Generation=61','Rendering61=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& $check -Output $out
if ((Test-Path $dest) -or (Test-Path $feedbackFile)) { throw 'Clean run used diagnostic evidence' }
Write-Host 'Test 61 verified dispatch-specific feedback, static access classes, ambiguity, loss and scope.'
