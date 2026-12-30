param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'event slot history'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Events45.ps1'
$file=Join-Path $out 'patrick-events45.txt'
$report=Join-Path $out 'test59-compute-events.csv'
@('Generation=59','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,ManualEnded,Status',
    'Manual01-110,Diagnostic,True,True,True,Complete',
    'Manual02-111,Diagnostic,False,True,True,Complete') | Set-Content "$out\test59-capture.csv"
$views=Join-Path $out 'test59-compute-views.csv'
$fixture=@('Segment,Program,Kind,Slot,Dword,Queue,Binding,Write,Test57ImageShape,VersionVerified,Observations,PlacedEventImage,BindingEvidence,DetailLossCumulative',
    'Manual01-110,39f0e9aeb156a61c,Direct,0,424,Main,SRV,0,Texture2D/1024/1024/1/9/83,False,3,2,Sampled,0',
    'Manual01-110,39f0e9aeb156a61c,Direct,0,448,Main,SRV,0,Texture2D/1/1/1/1/28,False,,,Unavailable,0',
    'Manual01-110,8bbcbda6008eaa37,Indirect,1,32,Main,SRV,0,Texture2D/1/1/1/1/28,False,2,2,Sampled,0',
    'Manual02-111,39f0e9aeb156a61c,Direct,0,424,Main,SRV,0,Texture2D/1024/1024/1/9/83,False,1,1,Sampled,0')
$fixture | Set-Content $views
$header='Segment,Epoch,Program,Kind,Slot,Dword,Status,Mirror,Shape,ResourceChange,EventMask,DeclaredWidth,DeclaredHeight,DeclaredDepth,DeclaredLevels,DeclaredFormat,HostWidth,HostHeight,HostDepth,HostLevels,HostFormat,VersionVerified,ObjectClass,PriorObject'
$a='110,1,39f0e9aeb156a61c,Direct,0,424,PlacedEventImage,CurrentRecord,Match,First,0,1024,1024,1,9,83,1024,1024,1,9,83,0,41,First'
$b=$a.Replace('110,1,','110,2,').Replace('First,0','Same,19').Replace('41,First','41,Same')
$c=$a.Replace('110,1,','110,3,').Replace('PlacedEventImage','Image').Replace('First,0','Moved,0').Replace('41,First','41,Same')
$d='110,4,8bbcbda6008eaa37,Indirect,1,32,PlacedEventImage,NoBacking,Unknown,Lost,12,1,1,1,1,28,0,0,0,0,0,0,0,Unknown'
$dispatch=Join-Path $out 'patrick-dispatch46.txt'
$epochs=Join-Path $out 'test59-compute-epochs.csv'
@('Segment,Program,Queue,CensusDirectCalls,CensusIndirectCalls',
    'Manual01-110,39f0e9aeb156a61c,Main,3,0','Manual01-110,8bbcbda6008eaa37,Main,0,2') |
    Set-Content "$out\test59-compute-inventory.csv"
@('Segment,Program,Epoch,Calls,Submits','110,39f0e9aeb156a61c,1,1,1','110,39f0e9aeb156a61c,1,1,1',
    '110,39f0e9aeb156a61c,2,1,1','110,8bbcbda6008eaa37,2,1,2','111,39f0e9aeb156a61c,7,1,1') |
    Set-Content $dispatch -Encoding ASCII
@($header,$a,$b,$c,$d,$a.Replace('110,1,','111,1,')) | Set-Content $file -Encoding ASCII
& $check -Output $out
$calls=@(Import-Csv -LiteralPath $epochs)
if ($calls.Count -ne 2 -or $calls[0].MultiCallEpochs -ne '1' -or $calls[0].Calls -ne '3' -or
    $calls[0].ActiveEpochs -ne '2' -or $calls[0].Status -cne 'Paired counts' -or $calls[1].Status -cne 'Partial' -or
    $calls[1].MultiCallEpochs -ne '0' -or $calls[1].MultiSubmitEpochs -ne '1' -or $calls[1].RemovalProven -cne 'False') {
    throw 'Epoch joining or multiple submission coverage incorrect'
}
$rows=@(Import-Csv -LiteralPath $report)
$x=$rows | Where-Object Dword -ceq '424'
$y=$rows | Where-Object Dword -ceq '32'
$z=$rows | Where-Object Dword -ceq '448'
if ($rows.Count -ne 3 -or $x.Coverage -cne 'Paired counts' -or $x.Samples -ne '3' -or
    $x.CountsMatch -cne 'True' -or $y.CountsMatch -cne 'False' -or $z.CountsMatch -or $z.CensusSamples -or
    $x.TaggedSamples -ne '3' -or $x.DistinctObjects -ne '1' -or $x.SameObjectMovedSlot -ne '1' -or
    $x.RepeatedObject -ne '2' -or $y.TaggedSamples -ne '0' -or
    $x.EventImages -ne '2' -or $x.HostRecordAndShape -ne '2' -or $x.Remake -ne '1' -or
    $x.Drain -ne '1' -or $x.Mip -ne '1' -or $x.SameBackingAddress -ne '1' -or
    $y.Coverage -cne 'Partial' -or $y.Retry -ne '1' -or $y.Release -ne '1' -or
    $y.AbsentBacking -ne '1' -or $z.Coverage -cne 'Unsampled' -or
    @($rows|Where-Object { $_.VersionVerified -cne 'False' -or $_.RemovalProven -cne 'False' -or $_.SavedMs }).Count) {
    throw 'Event census coverage, transition counts or evidence scope failed'
}
# A census drop elsewhere must not erase a site's counts, imply a clean
# census, or turn an absent observation into a measured zero.
($fixture -replace 'Sampled,0$', 'Partial,378') | Set-Content $views
& $check -Output $out
$x=Import-Csv -LiteralPath $report | Where-Object Dword -ceq '424'
if ($x.Coverage -cne 'Partial' -or $x.BindingEvidence -cne 'Partial' -or $x.CountsMatch -cne 'True' -or
    $x.DetailLossCumulative -cne '378' -or $x.CensusSamples -ne '3' -or $x.CensusEventImages -ne '2') {
    throw 'Paired partial observations were lost or misrepresented'
}
foreach ($invalid in '3,2,Sampled,378','3,2,Partial,0','3,4,Partial,378','3,2,Unavailable,0',',,Sampled,0') {
    ($fixture -replace '3,2,Sampled,0$', $invalid) | Set-Content $views
    $rejected=$false
    try { & $check -Output $out } catch { $rejected=$true }
    if (!$rejected -or (Test-Path $report)) { throw 'Inconsistent views accepted or stale event rows retained' }
}
$fixture | Set-Content $views
foreach ($bad in @($a.Replace('First,0','First,1'),$b.Replace('Same,19','Same,32'),
        $a.Replace('41,First','0,Same'),$a.Replace('41,First','16385,First'),$a.Replace('83,1024','83,8096'),$a.Replace('83,0','83,1'))) {
    @($header,$bad) | Set-Content $file -Encoding ASCII
    $rejected=$false
    try { & $check -Output $out } catch { $rejected=$true }
    if (!$rejected -or (Test-Path $report)) { throw 'Invalid event evidence accepted' }
}
@($header,$a) | Set-Content $file -Encoding ASCII
& $check -Output $out
@('Generation=59','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $check -Output $out
if ((Test-Path $report) -or (Test-Path $epochs)) { throw 'Clean run inherited diagnostic observations' }
Write-Host 'Verified Test 59 rotated object identities and per-epoch call counts.'
Write-Host 'Verified manual compute event slot histories, partial and absent observations and invalid evidence handling.'
