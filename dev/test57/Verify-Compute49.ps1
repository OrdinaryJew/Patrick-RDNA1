param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test57 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute partitions'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-compute49.txt'
$dest=Join-Path $out 'test57-compute-partitions.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=57','Rendering57=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status','Manual01-72,Diagnostic,True,True,True,Complete') | Set-Content "$out\test57-capture.csv"
$gpu=Join-Path $out 'patrick-compute32.txt'
$header='Segment,Epoch,Program,Anchor,Inputs,SameBuffers,OtherBuffers,SharedOutputs,Args,PriorUav,Unknown,Special,Loss'
$gpuHeader='Segment,Epoch,Program,Kind,Slot,Dword,ViewBytes,Offset,SampleBytes,Adjacent,BindingChanged,BytesChanged,X,Y,Z'
$a='72,75,8bbcbda6008eaa37,0000000000000000,7,0,0,0,OtherList,a1bf269d5b19f025,1,1,0'
$b='72,75,bc6ca78d5425c179,8bbcbda6008eaa37,8,7,1,10,OtherList,a1bf269d5b19f025,1,1,0'
$c='72,75,c7feccae4e01e454,8bbcbda6008eaa37,8,7,1,8,Unseen,0000000000000000,1,1,0'
$d='72,75,f22a76fcb967ee59,39f0e9aeb156a61c,5,1,4,1,Split,0000000000000000,1,1,0'
$ga='72,75,8bbcbda6008eaa37,Argument,0,0,12,0,12,0,0,0,420,2,1'
$gb='72,75,bc6ca78d5425c179,Argument,0,0,12,0,12,0,0,0,10,1,1'
$gc='72,75,c7feccae4e01e454,Argument,0,0,12,0,12,0,0,0,0,1,1'
@($header,$a,$b,$c,$d) | Set-Content $raw -Encoding ASCII
@($gpuHeader,$ga,$gb,$gc) | Set-Content $gpu -Encoding ASCII
& "$PSScriptRoot\Compute49.ps1" -Output $out
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 4 -or $rows[0].ThreeDispatchGroups -cne '850' -or
    $rows[1].SameRanges -cne '7' -or $rows[2].GroupObservation -cne 'Zero' -or
    $rows[3].GroupObservation -cne 'Unobserved' -or $rows[3].EpochArgumentGroups -or
    @($rows | Where-Object { $_.RemovalProven -ne 'False' -or $_.SavedMs }).Count) { throw 'Invalid partition evidence' }
foreach ($extra in $b,($b -replace ',0$',',1'),$b.Replace('7,1,10','7,1,0')) {
    @($header,$a,$extra,$c) | Set-Content $raw -Encoding ASCII
    if ($extra -ceq $b) { $b | Add-Content $raw -Encoding ASCII }
    & "$PSScriptRoot\Compute49.ps1" -Output $out
    if (@(Import-Csv -LiteralPath $dest | Where-Object ThreeDispatchGroups).Count) { throw 'Ambiguous, dropped or unrelated triplet counted' }
}
foreach ($bad in $b.Replace('7,1,10','7,2,10'),$b.Replace('OtherList','Split'),($c+'x')) {
    @($header,$a,$bad) | Set-Content $raw -Encoding ASCII
    & "$PSScriptRoot\Compute49.ps1" -Output $out
    if (Test-Path $dest) { throw 'Malformed partition accepted' }
}
@($header,$a,$b,$c) | Set-Content $raw -Encoding ASCII
@($gpuHeader,$ga,$gb,$gc,$gc) | Set-Content $gpu -Encoding ASCII
& "$PSScriptRoot\Compute49.ps1" -Output $out
if (Test-Path $dest) { throw 'Duplicate argument record accepted' }
@($gpuHeader,$ga,$gb,$gc) | Set-Content $gpu -Encoding ASCII
@('Generation=57','Rendering57=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& "$PSScriptRoot\Compute49.ps1" -Output $out
if (Test-Path $dest) { throw 'Clean run used diagnostic evidence' }
Write-Host 'Test 57 checked indirect partition counts, missing and zero dispatches, duplicate records, event loss and profile isolation.'
