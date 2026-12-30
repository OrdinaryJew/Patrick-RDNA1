param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute history'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-compute50.txt'
$dest=Join-Path $out 'test58-compute-history.csv'
$tiles=Join-Path $out 'test58-compute-tiles.csv'
$profile=Join-Path $out 'active-profile.txt'
$check=Join-Path $PSScriptRoot 'Compute50.ps1'
@('Generation=58','Rendering58=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status','Manual01-72,Diagnostic,True,True,True,Complete') | Set-Content "$out\test58-capture.csv"
$header='Segment,Epoch,Program,Role,Slot,Dword,Bytes,Scope,Producer,Ordinal,OutputSlot,OutputDword,OutputBytes,Offset,Unknown,Special,Loss'
$rows=@($header)
$i=0
foreach ($program in '8bbcbda6008eaa37','bc6ca78d5425c179','c7feccae4e01e454') {
    $rows+="72,75,$program,Args,0,0,12,OtherList,a1bf269d5b19f025,7,1,0,1024,$i,1,1,0"
    $rows+="72,75,$program,Read,1,8,293760,OtherList,a1bf269d5b19f025,7,1,16,293760,0,1,1,0"
    $i+=16
}
$rows+='72,76,39f0e9aeb156a61c,Read,1,40,97920,Adjacent,39f0e9aeb156a61c,10,1,80,97920,0,1,1,0'
$rows+='72,75,f22a76fcb967ee59,UAV,1,80,2088960,SameList,39f0e9aeb156a61c,10,1,104,2088960,0,1,1,0'
$rows+='72,75,f22a76fcb967ee59,Args,0,0,12,Mixed,0000000000000000,0,0,0,0,0,0,0,0'
$rows | Set-Content $raw -Encoding ASCII
& $check -Output $out
$r=Import-Csv $tiles
$history=@(Import-Csv $dest)
$adjacent=$history | Where-Object Scope -eq 'Adjacent'
if ($history.Count -ne 9 -or $adjacent.OutputDword -ne '80' -or $adjacent.EntireDescriptor -ne 'True' -or
    $r.ThreeSeparateRecords -ne 'True' -or $r.SamePayloadRange -ne 'True' -or $r.SameProducerForAll -ne 'True' -or
    $r.CrossList -ne 'True' -or $r.PixelCoverageProven -ne 'False' -or $r.RemovalProven -ne 'False') {
    throw 'Test 58 lost a historical output, argument record or scope'
}
$rows[5]=$rows[5].Replace('1024,32,','1024,20,')
$rows | Set-Content $raw -Encoding ASCII
& $check -Output $out
if ((Import-Csv $tiles).ThreeSeparateRecords -ne 'False') { throw 'Overlapping argument records counted as separate' }
foreach ($extra in $rows[1],($rows[1] -replace ',0$',',1')) {
    $rows | Set-Content $raw -Encoding ASCII
    $extra | Add-Content $raw -Encoding ASCII
    & $check -Output $out
    if (Test-Path $tiles) { throw 'Duplicate or dropped records allowed tile association' }
}
foreach ($bad in $rows[1].Replace('1024,0,','8,0,'),$rows[7].Replace('72,76,','72,75,'),($rows[1]+'x')) {
    @($header,$bad) | Set-Content $raw -Encoding ASCII
    & $check -Output $out
    if ((Test-Path $dest) -or (Test-Path $tiles)) { throw 'Malformed output binding accepted' }
}
$rows | Set-Content $raw -Encoding ASCII
@('Generation=58','Rendering58=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& $check -Output $out
if ((Test-Path $dest) -or (Test-Path $tiles)) { throw 'Clean run used diagnostic evidence' }
Write-Host 'Test 58 verified adjacent output history, argument separation, ambiguous records and profile isolation.'
