param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'first overlapping use'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-uses47.txt'
$dest=Join-Path $out 'test52-compute-uses.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=52','Rendering52=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status','Manual01-72,Diagnostic,True,True,True,Complete') | Set-Content "$out\test52-capture.csv"
$header='Segment,Epoch,Program,Slot,Dword,Resource,Bytes,SourceOps,Next,NextKind,ReadOverlap,UavOverlap,NextSlot,NextDword,NextOps,UnknownViews,Special,LostEvents'
$first='72,11,39f0e9aeb156a61c,1,96,Buffer,100,2,cb6adcc6da2613ff,Direct,1,1,1,32,3,0,0,0'
$second='72,11,8bbcbda6008eaa37,1,88,Image,0,16,0000000000000000,None,0,0,4294967295,4294967295,16,2,1,0'
$atomic='72,12,8bbcbda6008eaa37,1,88,Image,0,16,bc6ca78d5425c179,Indirect,0,1,1,48,20,2,1,1'
@($header,$first,$first.Replace('72,11','72,12'),$second,$atomic,$atomic.Replace('72,12','73,12')) | Set-Content $raw -Encoding ASCII
& "$PSScriptRoot\Compute47.ps1" -Output $out
$rows=@(Import-Csv -LiteralPath $dest)
$a=$rows | Where-Object NextKind -eq 'Direct'
$b=$rows | Where-Object NextKind -eq 'None'
$c=$rows | Where-Object NextKind -eq 'Indirect'
if ($rows.Count -ne 3 -or $a.Samples -ne '2' -or $a.LastEpoch -ne '12' -or $a.NextUavInstructions -cne 'Load+Store' -or
    $a.ReadOrAtomicEvidence -ne 'True' -or $b.NextProgram -or $b.WithUnknownViews -ne '1' -or
    $c.NextUavInstructions -cne 'Atomic+Unknown' -or $c.ReadOrAtomicEvidence -ne 'True' -or $c.WithEventLoss -ne '1' -or
    @($rows | Where-Object { $_.RemovalProven -ne 'False' -or $_.SavedMs }).Count) { throw 'UAV observations were conflated with removed work' }
foreach ($bad in $first.Replace('1,32,3','1,32,32'),$second.Replace('Image,0','Image,1'),($atomic+'s')) {
    @($header,$first,$bad) | Set-Content $raw -Encoding ASCII
    & "$PSScriptRoot\Compute47.ps1" -Output $out
    if (Test-Path $dest) { throw 'Invalid observations retained' }
}
@($header,$first) | Set-Content $raw -Encoding ASCII
@('Generation=52','Rendering52=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& "$PSScriptRoot\Compute47.ps1" -Output $out
if (Test-Path $dest) { throw 'Clean used diagnostic evidence' }
Write-Host 'Test 52 first-use overlap, atomic reads, missing observations and segment isolation verified.'
