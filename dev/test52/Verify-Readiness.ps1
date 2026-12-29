param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'stored command rollup'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-device43.txt'
$dest=Join-Path $out 'test52-readiness.csv'
$sites=Join-Path $out 'test52-device.csv'
$receipt=Join-Path $out 'test52-static-evidence.csv'
$profile=Join-Path $out 'active-profile.txt'
$capture=Join-Path $out 'test52-capture.csv'
function Set-Arm43([string]$Mode) {
    @('Generation=52','Rendering52=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True',
        "CaptureMode=$Mode","ProfileGpu=$($Mode -ceq 'Diagnostic')") | Set-Content $profile
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,$Mode,True,True,True,Complete") | Set-Content $capture
}
function Get-Rollup43 {
    & "$PSScriptRoot\Readiness.ps1" -Output $out
    $rows=@(Import-Csv -LiteralPath $dest)
    if ($rows.Count -ne 1 -or $rows[0].Segment -cne $id) { throw 'Unexpected segment' }
    $rows[0]
}
Set-Arm43 Diagnostic
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$g='Segment,Capture,Arm,StaticArm,ReceiptsPaired,Invalid,Evidence,StoredCommandSkips,StoredSkipObserved,SampledStoredTriangles,Requested,ResidentRows,QualifiedKeys,OnlineQualificationObserved'
$s='Segment,StaticArm,ReceiptsValid,Evidence,FullStored,StoredTriangleSlots,IndexedWithLiveAttributes,source41_attempts,source41_keys'
$o='Segment,Capture,StoredArm,CommandEvidence,SampledFullStoredCommands,VisibilityFile,StoredWithPassedSamples,replay42_prior_offer,replay42_session_offer'
@($g,"$id,Diagnostic,Candidate,Candidate,True,0,Direct vertex only,0,False,0,1,21,0,False") | Set-Content "$out\test52-gates.csv"
@($s,"$id,Candidate,True,Indexed only,0,0,4104,371,0") | Set-Content $receipt
@($o,"$id,Diagnostic,Candidate,Indexed only,0,Sampled,1,0,0") | Set-Content "$out\test52-outcomes.csv"
@('CandidateCharts,ConfirmedRoad,AuthorizesReplay','52,False,False') | Set-Content "$out\test52-road-coverage.csv"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Dword,Bytes,Status,PriorLaunch,EarlierEpoch,SameShape,SameAttributes,SamePositions,Conflicted,Stored,Direct,ComparedMask,ChangedMask'
$pair='ff2afa5e9a460ff0,3084ebdc38f9b9ec'
$one="1767225600000,41,0123456789abcdef,$pair,28,8,64,Paired,1,0,1,1,1,0,1,0,65535,24"
$two="1767225600001,42,0123456789abcde0,$pair,28,8,64,Missing,0,0,0,0,0,0,0,0,0,0"
$end="1767225780000,43,0123456789abcde1,$pair,28,8,64,Paired,0,1,1,0,1,1,1,0,0,0"
@($head,$one,$two,$end) | Set-Content $raw -Encoding ASCII
$x=Get-Rollup43
$d=@(Import-Csv $sites)
if ($x.FullStored -cne '0' -or $x.SessionCandidateCharts -cne '52' -or $x.RoadIdentityVerified -cne 'False' -or
    $x.DeviceSitePairs -cne '1' -or $x.Finding -cne 'No verified source key' -or $d.Count -ne 1 -or
    $d[0].Attempts -cne '2' -or $d[0].Missing -cne '1' -or $d[0].PriorAllMatched -cne '1' -or
    $d[0].ChangedWordUnion -cne '24' -or $d[0].AuthorizesReplay -cne 'False') { throw 'Diagnostic observations, time bounds or receipt isolation' }
$more=$end.Replace('1767225780000','1767225779999').Replace('1,0,0,0','1,1,0,0')
@($head,$one,$more) | Set-Content $raw -Encoding ASCII
$x=Get-Rollup43
$d=@(Import-Csv $sites)
if ($d.Count -ne 2 -or $x.DeviceSitePairs -cne '2' -or $x.FullStored -cne '0') { throw 'Direct and indirect observations mixed' }
foreach ($bad in $one,$two.Replace('Missing,0,0','Paired,1,1'),$one.Replace('65535,24','0,24').Replace('abcdef','abcde2')) {
    @($head,$one,$bad) | Set-Content $raw -Encoding ASCII
    $x=Get-Rollup43
    if ($x.DeviceFile -cne 'Invalid' -or $x.DeviceSitePairs -or [IO.File]::Exists($sites) -or $x.FullStored -cne '0') { throw 'Malformed GPU-only sample accepted' }
}
[IO.File]::WriteAllText($raw,"$head`n$one")
if ((Get-Rollup43).DeviceFile -cne 'Invalid') { throw 'Truncated device receipt accepted' }
[IO.File]::Delete($raw)
if ((Get-Rollup43).DeviceFile -cne 'Missing') { throw 'Missing device receipt was counted' }

Set-Arm43 Clean
@($g,"$id,Clean,Candidate,Candidate,True,0,Stored skip,1,True,28,1,21,1,False") | Set-Content "$out\test52-gates.csv"
@($o,"$id,Clean,Candidate,Stored mesh bypass confirmed,1,Missing,,1,0") | Set-Content "$out\test52-outcomes.csv"
$good="$id,Candidate,True,Stored mesh bypass confirmed,1,28,7,42,2"
@($s,$good) | Set-Content $receipt
$x=Get-Rollup43
if ($x.DeviceFile -cne 'Disabled' -or $x.SessionCandidateCharts -or $x.FullStored -cne '1' -or
    $x.TriangleSlots -cne '28' -or $x.PriorOffers -cne '1') { throw 'Clean command lost or diagnostic data leaked' }
@($g,"$id,Clean,Candidate,Candidate,True,0,Stored skip,1,True,28,1,21,0,True") | Set-Content "$out\test52-gates.csv"
if ((Get-Rollup43).FullStored) { throw 'An unqualified clean bank used a diagnostic-only admission' }
@($g,"$id,Clean,Candidate,Candidate,True,0,Stored skip,1,True,28,1,21,1,False") | Set-Content "$out\test52-gates.csv"
foreach ($bad in $good.Replace(',28,',',27,'),$good.Replace(',True,',',False,'),$good.Replace(',1,28,',',2,28,'),"$good`n$good") {
    @($s,$bad) | Set-Content $receipt
    $x=Get-Rollup43
    if ($x.FullStored -or $x.Finding -cne 'Inconclusive') { throw 'Invalid or duplicate proof counted' }
}
@($s,$good) | Set-Content $receipt
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,False,False,False,Incomplete") | Set-Content $capture
& "$PSScriptRoot\Readiness.ps1" -Output $out
if ([IO.File]::Exists($dest)) { throw 'Incomplete capture retained an old report' }
