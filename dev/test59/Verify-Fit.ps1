param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'fit audit'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-templates46.txt'
$dest=Join-Path $out 'test59-fit.csv'
$capture=Join-Path $out 'test59-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=59','Rendering59=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,2,0'
$pair='443890ea4e874255,af0cbb33fc5c402f'
$prior="1767225600005,6,0000000000000006,$pair,56,Prior,Validated,9,4,5,5,0,1,1,1,1,2,0"
$miss="1767225600006,7,0000000000000007,$pair,56,Prior,Miss,9,0,0,0,0,0,0,0,0,2,0"
$tie="1767225600007,8,0000000000000008,$pair,56,Prior,Miss,9,0,0,0,0,0,0,0,0,2,0"
$fail="1767225600008,9,0000000000000009,$pair,56,Prior,Mismatch,9,4,5,5,0,0,1,1,1,1,0"
$late="1767225780000,10,000000000000000a,$pair,56,Prior,Revoked,9,0,0,0,0,0,0,0,0,1,0"
@($head,$inventory,$prior,$miss,$tie,$fail,$late) | Set-Content -LiteralPath $raw -Encoding ASCII
& "$PSScriptRoot\Templates.ps1" -Output $out
$fitpath=Join-Path $out 'patrick-fit47.txt'
$cols='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Relation,Origin,RefId,Candidates,ChangedWords,Vertices,Anchors,HeldOut,Projected,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,FailedAxes,MaxPPM,MaxDepthPPB,AuthorizesReplay'
$a="1767225600005,6,0000000000000006,$pair,56,Body,Prior,1,1,0,9,4,5,5,1,1,1,1,0,2,4,0"
$b="1767225600006,7,0000000000000007,$pair,56,Attributes,Prior,1,1,5,9,4,5,5,1,1,1,10,0,6,20,0"
$c="1767225600007,8,0000000000000008,$pair,56,Ambiguous,None,0,2,0,9,0,0,0,0,0,0,0,0,0,0,0"
$d="1767225600008,9,0000000000000009,$pair,56,Body,Prior,1,1,0,9,4,5,5,0,1,1,1,2,27,4,0"
$e="1767225780000,10,000000000000000a,$pair,56,Revoked,None,0,0,0,9,0,0,0,0,0,0,0,0,0,0,0"
@($cols,$a,$b,$c,$d,$e) | Set-Content -LiteralPath $fitpath -Encoding ASCII
& "$PSScriptRoot\Fit.ps1" -Output $out
$rows=@(Import-Csv -LiteralPath $dest)
$body=$rows | Where-Object Relation -ceq 'Body'
$alt=$rows | Where-Object Relation -ceq 'Attributes'
$tied=$rows | Where-Object Relation -ceq 'Ambiguous'
if ($rows.Count -ne 3 -or $body.Samples -ne '2' -or $body.DistinctReferences -ne '1' -or
    $body.BodyValidated -ne '1' -or $body.ProjectionOnlyPasses -ne '1' -or
    $body.FailedAxesMask -ne '2' -or $body.MaxCoordinatePPM -ne '27' -or $body.MaxDepthPPB -ne '4' -or
    $alt.AlternativeFits -ne '1' -or $alt.BodyValidated -ne '0' -or $alt.ChangedWordMask -ne '5' -or
    $tied.Scored -ne '0' -or $tied.DistinctReferences -ne '0' -or $alt.AuthorizesReplay -ne 'False' -or $alt.SavedMs) {
    throw 'Test 59 failed to distinguish exact compact bodies from secondary candidates'
}
foreach ($bad in @($a,$b.Replace('Prior','Session'),$b.Replace('1,1,5,9','1,1,1024,9'),($b+'1'),$b.Replace('Attributes','Body'))) {
    @($cols,$a,$bad,$c,$d,$e) | Set-Content -LiteralPath $fitpath -Encoding ASCII
    & "$PSScriptRoot\Fit.ps1" -Output $out
    if ([IO.File]::Exists($dest)) {throw 'Test 59 accepted conflicting fit records'}
}
@($cols,$a,$b,$c,$d) | Set-Content -LiteralPath $fitpath -Encoding ASCII
& "$PSScriptRoot\Fit.ps1" -Output $out
if ([IO.File]::Exists($dest)) {throw 'Truncated fit records accepted'}
Write-Host 'Test 59 verified attribute drift, ambiguous fits, projection-only mismatches, sample identity and report isolation.'
