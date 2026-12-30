param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test47 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'source coverage fixture'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-coverage45.txt'
$dest=Join-Path $out 'test47-coverage.csv'
$capture=Join-Path $out 'test47-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=47','Rendering47=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Mesh,Pixel,Epoch,Result,Reason,Slot,Dword,Bytes,Locator,Tables,RootViews'
$pair='443890ea4e874255,af0cbb33fc5c402f'
$a="1767225600000,$pair,2,Table,InlineHeapSrv,0,3,48,1,2,2"
$b="1767225660000,$pair,3,Table,InlineHeapSrv,0,3,32,0,2,2"
$c="1767225720000,$pair,4,Table,InlineHeapSrv,0,3,64,1,2,2"
$d="1767225779999,$pair,5,Sealed,PrivateSnapshot,,,32,1,2,2"
$rows=@($head,$a.Replace('1767225600000','1767225599999'),$a,$a,$b,$c,$d,
    $d.Replace('1767225779999','1767225780000'),$a.Replace('0,3,48','0,4,48'),
    $a.Replace('0,3,48',',3,48'),$a.Replace('4438','4439'),$a.Replace('InlineHeapSrv','InlineBacking'))
$rows | Set-Content $raw -Encoding ASCII
$details=Join-Path $out 'test47-blockers.csv'
$ready=Join-Path $out 'test47-readiness.csv'
$refHeader='Segment,Capture,ReceiptsValid,SourceAttempts'
function Get-Coverage45 {
    & "$PSScriptRoot\Coverage.ps1" -Output $out
    if (Test-Path -LiteralPath $dest) { Import-Csv -LiteralPath $dest }
}
@($refHeader,"$id,Diagnostic,True,12") | Set-Content $ready
$r=@(Get-Coverage45)
$sites=@(Import-Csv -LiteralPath $details)
if ($r.Count -ne 1 -or $r[0].FileStatus -cne 'Sampled' -or $r[0].ObservedRows -cne '9' -or
    $r[0].SourceAttempts -cne '12' -or $r[0].AttemptsMinusObserved -cne '3' -or $r[0].Comparison -cne 'FewerRows' -or
    $r[0].SealedRows -cne '1' -or $r[0].CompleteProven -cne 'False' -or $r[0].AuthorizesReplay -cne 'False') {
    throw 'Coverage must preserve repeated attempts and use only rows inside the capture'
}
$top=$sites[0]
if ($sites.Count -ne 6 -or $top.ObservedRows -cne '4' -or $top.LocatorRows -cne '3' -or
    $top.Minute1 -cne '2' -or $top.Minute2 -cne '1' -or $top.Minute3 -cne '1' -or
    $top.MinBytes -cne '32' -or $top.MaxBytes -cne '64' -or $top.Dword -cne '3' -or $top.Slot -cne '0') {
    throw 'Different pairs, reasons and sites must remain distinct'
}
@($refHeader,"$id,Diagnostic,True,9") | Set-Content $ready
$r=Get-Coverage45
if ($r.Comparison -cne 'EqualCount' -or $r.CompleteProven -cne 'False') { throw 'An equal count is not proof' }
@($refHeader,"$id,Diagnostic,True,8") | Set-Content $ready
$r=Get-Coverage45
if ($r.Comparison -cne 'MoreRows' -or $r.AttemptsMinusObserved -cne '-1') { throw 'Unexpected surplus was hidden' }
@($refHeader,"$id,Diagnostic,True,1","$id,Diagnostic,True,1") | Set-Content $ready
if ((Get-Coverage45).Comparison -cne 'NoReference') { throw 'Duplicate reference accepted' }
@($refHeader,"$id,Diagnostic,False,1") | Set-Content $ready
if ((Get-Coverage45).Comparison -cne 'NoReference') { throw 'Failed reference accepted' }
[IO.File]::Delete($ready)
if ((Get-Coverage45).Comparison -cne 'NoReference') { throw 'Missing reference accepted' }
foreach ($bad in $d.Replace('PrivateSnapshot','Other'),$a.Replace('0,3,48','256,3,48'),$a.Replace('0,3,48','0,4294967295,48'),'partial') {
    @($head,$a,$bad) | Set-Content $raw -Encoding ASCII
    $r=Get-Coverage45
    if ($r.FileStatus -cne 'Invalid' -or $r.ObservedRows -or [IO.File]::Exists($details)) { throw 'Malformed evidence counted' }
}
[IO.File]::WriteAllText($raw,$head+[Environment]::NewLine+$a)
if ((Get-Coverage45).FileStatus -cne 'Invalid') { throw 'Unfinished file counted' }
[IO.File]::WriteAllText($raw,($head,$a,$b,'1767225780000,' -join [Environment]::NewLine))
$r=Get-Coverage45
if ($r.FileStatus -cne 'PartialTail' -or $r.ObservedRows -ne 2 -or $r.CompleteProven -ne 'False') { throw 'Lost bounded prefix after torn tail' }
[IO.File]::WriteAllText($raw,($head,$a,'malformed',$b,'1767225780000,' -join [Environment]::NewLine))
if ((Get-Coverage45).FileStatus -cne 'Invalid') { throw 'Malformed interior accepted with torn tail' }
[IO.File]::Delete($raw)
if ((Get-Coverage45).FileStatus -cne 'Missing') { throw 'Missing sample called zero' }
$rows | Set-Content $raw -Encoding ASCII
@('Generation=47','Rendering47=Candidate','CaptureMode=Clean','ProfileGpu=True') | Set-Content $profile
if (@(Get-Coverage45).Count -or [IO.File]::Exists($details)) { throw 'Clean output retained diagnostic rows' }
Write-Host 'Test 47 source coverage verified'
