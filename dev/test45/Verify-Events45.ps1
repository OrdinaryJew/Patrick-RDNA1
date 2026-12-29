param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test45 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'event slot history'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Events45.ps1'
$file=Join-Path $out 'patrick-events45.txt'
$report=Join-Path $out 'test45-compute-events.csv'
@('Generation=45','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,ManualEnded,Status',
    'Manual01-110,Diagnostic,True,True,True,Complete',
    'Manual02-111,Diagnostic,False,True,True,Complete') | Set-Content "$out\test45-capture.csv"
@('Segment,Program,Kind,Slot,Dword,Queue,Binding,Write,Test44ImageShape,VersionVerified,Observations,PlacedEventImage',
    'Manual01-110,39f0e9aeb156a61c,Direct,0,424,Main,SRV,0,Texture2D/1024/1024/1/9/83,False,3,2',
    'Manual01-110,39f0e9aeb156a61c,Direct,0,448,Main,SRV,0,Texture2D/1/1/1/1/28,False,,',
    'Manual01-110,8bbcbda6008eaa37,Indirect,1,32,Main,SRV,0,Texture2D/1/1/1/1/28,False,2,2',
    'Manual02-111,39f0e9aeb156a61c,Direct,0,424,Main,SRV,0,Texture2D/1024/1024/1/9/83,False,1,1') |
    Set-Content "$out\test45-compute-views.csv"
$header='Segment,Epoch,Program,Kind,Slot,Dword,Status,Mirror,Shape,ResourceChange,EventMask,DeclaredWidth,DeclaredHeight,DeclaredDepth,DeclaredLevels,DeclaredFormat,HostWidth,HostHeight,HostDepth,HostLevels,HostFormat,VersionVerified'
$a='110,1,39f0e9aeb156a61c,Direct,0,424,PlacedEventImage,CurrentRecord,Match,First,0,1024,1024,1,9,83,1024,1024,1,9,83,0'
$b=$a.Replace('110,1,','110,2,').Replace('First,0','Same,19')
$c=$a.Replace('110,1,','110,3,').Replace('PlacedEventImage','Image').Replace('First','Moved')
$d='110,4,8bbcbda6008eaa37,Indirect,1,32,PlacedEventImage,NoBacking,Unknown,Lost,12,1,1,1,1,28,0,0,0,0,0,0'
@($header,$a,$b,$c,$d,$a.Replace('110,1,','111,1,')) | Set-Content $file -Encoding ASCII
& $check -Output $out
$rows=@(Import-Csv -LiteralPath $report)
$x=$rows | Where-Object Dword -ceq '424'
$y=$rows | Where-Object Dword -ceq '32'
$z=$rows | Where-Object Dword -ceq '448'
if ($rows.Count -ne 3 -or $x.Coverage -cne 'Paired counts' -or $x.Samples -ne '3' -or
    $x.EventImages -ne '2' -or $x.HostRecordAndShape -ne '2' -or $x.Remake -ne '1' -or
    $x.Drain -ne '1' -or $x.Mip -ne '1' -or $x.SameBackingAddress -ne '1' -or
    $y.Coverage -cne 'Partial' -or $y.Retry -ne '1' -or $y.Release -ne '1' -or
    $y.AbsentBacking -ne '1' -or $z.Coverage -cne 'Unsampled' -or
    @($rows|Where-Object { $_.VersionVerified -cne 'False' -or $_.RemovalProven -cne 'False' -or $_.SavedMs }).Count) {
    throw 'Event census coverage, transition counts or evidence scope failed'
}
foreach ($bad in @($a.Replace('First,0','First,1'),$b.Replace('Same,19','Same,32'),
        $a.Replace('83,1024','83,8096'),$a.Replace('83,0','83,1'))) {
    @($header,$bad) | Set-Content $file -Encoding ASCII
    $rejected=$false
    try { & $check -Output $out } catch { $rejected=$true }
    if (!$rejected -or (Test-Path $report)) { throw 'Invalid event evidence accepted' }
}
@($header,$a) | Set-Content $file -Encoding ASCII
& $check -Output $out
@('Generation=45','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $check -Output $out
if (Test-Path $report) { throw 'Clean run inherited diagnostic observations' }
Write-Host 'Verified manual compute event slot histories, partial and absent observations and invalid evidence handling.'
