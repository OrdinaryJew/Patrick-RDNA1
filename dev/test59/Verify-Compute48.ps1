param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'bounded range traces'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-compute48.txt'
$dest=Join-Path $out 'test59-compute-ranges.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=59','Rendering59=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status','Manual01-72,Diagnostic,True,True,True,Complete') | Set-Content "$out\test59-capture.csv"
$header='Segment,Epoch,Program,Slot,Dword,Sample,Hop,Next,NextKind,Role,Span,OverlapBytes,NextOps,IndirectRange,RootWords,Unknown,Special,Loss'
$a='72,11,39f0e9aeb156a61c,1,104,1,1,f22a76fcb967ee59,Indirect,UAV,SameBufferRange,2088960,2,Unknown,Changed,1,1,0'
$b='72,11,39f0e9aeb156a61c,1,104,1,2,cb6adcc6da2613ff,Direct,Read,PartialBuffer,128,16,Unknown,Changed,1,1,0'
$c='72,11,8bbcbda6008eaa37,1,88,2,1,bc6ca78d5425c179,Indirect,UAV,Disjoint,0,3,Separate,Same,1,1,2'
@($header,$a,$c,$b,$c.Replace('72,11','73,11')) | Set-Content $raw -Encoding ASCII
& "$PSScriptRoot\Compute48.ps1" -Output $out
$rows=@(Import-Csv -LiteralPath $dest)
$next=$rows | Where-Object Contact -eq '2'
$image=$rows | Where-Object DescriptorSpan -eq 'Disjoint'
if ($rows.Count -ne 3 -or $next.PriorContact -cne 'f22a76fcb967ee59/Indirect/UAV/SameBufferRange' -or
    $next.IntersectionBytes -ne '128' -or $image.WithEventLoss -ne '1' -or $image.NextUavInstructions -cne 'Load+Store' -or
    @($rows | Where-Object { $_.RemovalProven -ne 'False' -or $_.SavedMs }).Count) { throw 'Lost descriptor boundaries or fabricated savings' }
foreach ($bad in $a,$b.Replace('72,11','72,12'),$b.Replace('128,16','0,16'),$c.Replace('Disjoint,0','Disjoint,1'),($b+'s')) {
    @($header,$a,$bad) | Set-Content $raw -Encoding ASCII
    & "$PSScriptRoot\Compute48.ps1" -Output $out
    if (Test-Path $dest) { throw 'Invalid contact chain retained' }
}
@($header,$a) | Set-Content $raw -Encoding ASCII
@('Generation=59','Rendering59=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& "$PSScriptRoot\Compute48.ps1" -Output $out
if (Test-Path $dest) { throw 'Clean used diagnostic evidence' }
Write-Host 'Test 59 checked bounded descriptor spans, distinct contacts, list continuity and incomplete records.'
