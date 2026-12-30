param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') {throw 'Expected isolated fixture'}
$out=Join-Path $Root 'joined device observations'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-join47.txt'
$dest=Join-Path $out 'test59-join.csv'
$sites=Join-Path $out 'test59-join-sites.csv'
$profile=Join-Path $out 'active-profile.txt'
$window=Join-Path $out 'test59-coverage.csv'
$check=Join-Path $PSScriptRoot 'Join.ps1'
@('Generation=59','Rendering59=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,StartUtcMs,EndExclusiveUtcMs','Manual01-100,1767225600000,1767225780000') | Set-Content $window
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stop,Count,Ordinal,Slot,Dword,Bytes,Class,SetClass,Status'
$pair='674baed2c9ef9873,86077023d6c1ec62'
$a="1767225600000,1,0000000000000001,$pair,Root,2,1,0,424,2048,2,1,Valid"
$b="1767225600000,1,0000000000000001,$pair,Root,2,2,1,32,64,3,1,Valid"
$c="1767225600001,1,0000000000000002,$pair,Root,2,1,0,424,2048,2,1,Valid"
$d="1767225600001,1,0000000000000002,$pair,Root,2,2,1,32,64,3,1,Valid"
$e="1767225600002,2,0000000000000003,$pair,Root,2,1,0,424,2048,2,1,Valid"
$f="1767225600002,2,0000000000000003,$pair,Root,2,2,1,32,64,3,1,Valid"
$g="1767225600003,3,0000000000000004,$pair,Root,2,1,0,424,2048,2,4,Valid"
$h="1767225600003,3,0000000000000004,$pair,Root,2,2,1,32,64,5,4,Valid"
$i="1767225600004,4,0000000000000005,$pair,Root,2,1,0,424,2048,0,0,MapFailed"
$j="1767225600004,4,0000000000000005,$pair,Root,2,2,1,32,64,0,0,MapFailed"
$end="1767225780000,5,0000000000000006,$pair,Root,1,1,0,424,2048,2,6,Valid"

$log=Join-Path $out 'patrick-templates46.txt'
$summary=Join-Path $out 'test59-templates.csv'
@('Segment,Mode,FileStatus,InventoryStatus,AuthorizesReplay','Manual01-100,Diagnostic,Sampled,Loaded,False') | Set-Content $summary
@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay',
  '0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,1,0',
  "1767225600000,1,0000000000000001,$pair,48,Learning,Saved,9,3,6,6,0,1,1,1,5,2,0",
  "1767225600002,2,0000000000000003,$pair,48,Session,Validated,9,3,6,6,0,1,1,1,3,2,0",
  "1767225600003,5,0000000000000004,$pair,48,Session,Validated,9,3,6,6,0,1,1,1,8,2,0") | Set-Content $log

# The later epoch lands first, two earlier draws share one epoch, then
# just one site changes. Failed maps cannot be used as matching classes.
@($head,$e,$f,$a,$b,$c,$d,$g,$h,$i,$j,$end) | Set-Content $raw
& $check -Output $out
$r=@(Import-Csv -LiteralPath $dest)
$s=@(Import-Csv -LiteralPath $sites)
if ($r.Count -ne 1 -or $r[0].Observations -ne '5' -or $r[0].MapFailed -ne '1' -or $r[0].Valid -ne '4' -or
    $r[0].DistinctClasses -ne '2' -or $r[0].CrossEpochClasses -ne '1' -or $r[0].CrossEpochSamples -ne '1' -or
    $r[0].TemplateJoined -ne '2' -or $r[0].TemplateSaved -ne '1' -or $r[0].TemplateValidated -ne '1' -or
    $r[0].ValidatedOnRecurringClass -ne '1' -or $r[0].AuthorizesReplay -ne 'False' -or $r[0].SavedMs -or
    $s.Count -ne 2 -or $s[0].CrossEpochSamples -ne '2' -or $s[1].CrossEpochSamples -ne '1') {
    throw 'Unexpected multi-input recurrence or template join'
}
# Adjacent recordings partition the boundary draw. Matching the same
# layout in separate segments must not create a cross-epoch match.
Add-Content $window 'Manual02-200,1767225780000,1767225960000'
& $check -Output $out
$r=@(Import-Csv -LiteralPath $dest)
if ($r.Count -ne 2 -or $r[0].Observations -ne '5' -or $r[1].Segment -ne 'Manual02-200' -or
    $r[1].Observations -ne '1' -or $r[1].CrossEpochSamples -ne '0' -or $r[1].TemplateEvidence -ne 'False') {
    throw 'Overlapping counts, dropped boundary draw or template evidence inherited between drives'
}
@('Segment,StartUtcMs,EndExclusiveUtcMs','Manual01-100,1767225600000,1767225780000') | Set-Content $window
[IO.File]::Delete($summary)
& $check -Output $out
$r=@(Import-Csv -LiteralPath $dest)
if ($r[0].TemplateEvidence -ne 'False' -or $r[0].TemplateJoined -ne '0' -or $r[0].Valid -ne '4') {throw 'Unverified template overlap'}
foreach ($invalid in @($a,$b.Replace('1,32,64','0,424,64'),$b.Replace('3,1,Valid','3,1,MapFailed'),
    $b.Replace('3,1,Valid','3,2,Valid'),$b.Replace('3,1,Valid','2,1,Valid'),$b.Replace('1,32,64','1,32,65536'),'malformed')) {
    @($head,$a,$invalid) | Set-Content $raw
    & $check -Output $out
    if ([IO.File]::Exists($dest) -or [IO.File]::Exists($sites)) {throw 'Accepted invalid device set'}
}
@($head,$a,$b,$a,$b) | Set-Content $raw
& $check -Output $out
if ([IO.File]::Exists($dest)) {throw 'Accepted duplicate input ID'}
@($head,$a) | Set-Content $raw
& $check -Output $out
if ([IO.File]::Exists($dest)) {throw 'Accepted incomplete device set'}
@($head,$a,$b) | Set-Content $raw
@('Generation=59','Rendering59=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& $check -Output $out
if ([IO.File]::Exists($dest) -or [IO.File]::Exists($sites)) {throw 'Clean must not report diagnostic copies'}
Write-Host 'Test 59 verified device view and grouped recurrence, command identity and template alignment.'
