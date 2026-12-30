param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'follow fixture'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-follow46.txt'
$dest=Join-Path $out 'test52-follow.csv'
$capture=Join-Path $out 'test52-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=52','Rendering52=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"

@('Segment,StartUtcMs,EndExclusiveUtcMs',"$id,1767225600000,1767225780000") | Set-Content "$out\test52-coverage.csv"
$head='UtcMs,Mesh,Pixel,Epoch,FirstSlot,FirstDword,FirstBytes,NextReason,NextSlot,NextDword,NextBytes'
$a='1767225600000,45f081396c2c59ba,59b1ba494f18c894,1,0,0,65536,RemainingViewsPlanned,256,4294967295,0'
$b='1767225600001,45f081396c2c59ba,59b1ba494f18c894,2,0,0,65536,DeviceOnly,1,424,2048'
$check=Join-Path $PSScriptRoot 'Follow.ps1'
[IO.File]::WriteAllText($raw,($head,$a,$b,$b,$a.Replace('600000','780000'),'1767' -join [Environment]::NewLine))
& $check -Output $out
$r=@(Import-Csv $dest)
if ($r.Count -ne 2 -or $r[0].ObservedRows -ne '2' -or $r[0].NextReason -cne 'DeviceOnly' -or
    $r[1].NextSlot -or $r[1].NextDword -or $r[1].AuthorizesReplay -ne 'False' -or $r[0].TruncatedTail -ne 'True') {throw 'Second blocker attribution failed'}
@($head,$a,'malformed',$b) | Set-Content $raw
& $check -Output $out
if ([IO.File]::Exists($dest)) {throw 'Invalid observation accepted'}
@($head,$a,$b) | Set-Content $raw
@('Generation=52','ProfileGpu=False','CaptureMode=Clean') | Set-Content $profile
& $check -Output $out
if ([IO.File]::Exists($dest)) {throw 'Unexpected Clean observations'}
Write-Host 'Verified Test 52 follow-up inspection without source promotion.'
