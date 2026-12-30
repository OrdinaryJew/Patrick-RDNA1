param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test56 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'prior template validation'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-templates46.txt'
$dest=Join-Path $out 'test56-templates.csv'
$capture=Join-Path $out 'test56-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=56','Rendering56=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,1,0'
$pair='443890ea4e874255,af0cbb33fc5c402f'
$seed="1767225600000,1,0000000000000001,$pair,56,Learning,First,9,0,0,0,0,0,0,0,0,1,0"
$passed="1767225600001,2,0000000000000002,$pair,56,Learning,Passed,9,3,6,6,1,1,1,1,0,1,0"
$saved="1767225600002,3,0000000000000003,$pair,56,Learning,Saved,9,3,6,6,0,1,1,1,31,2,0"
$session="1767225600003,4,0000000000000004,$pair,56,Session,Validated,9,3,6,6,0,1,1,1,210,2,0"
$revoked="1767225600004,5,0000000000000005,$pair,56,Session,Invalidated,9,3,6,6,0,0,1,0,360,1,0"
$prior="1767225600005,6,0000000000000006,$pair,56,Prior,Validated,9,4,5,5,1,1,1,1,0,1,0"
$miss="1767225600006,7,0000000000000007,$pair,56,Prior,Miss,9,0,0,0,0,0,0,0,0,1,0"
$late="1767225780000,8,0000000000000008,$pair,56,Prior,Validated,9,3,6,6,0,1,1,1,115,1,0"
function Read-TemplateFixture46 {
    & "$PSScriptRoot\Templates.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
@($head,$inventory,$seed,$passed,$saved,$session,$revoked,$prior,$late) | Set-Content $raw -Encoding ASCII
$r=Read-TemplateFixture46
if ($r.FileStatus -ne 'Sampled' -or $r.Samples -ne '6' -or $r.ActiveAtLaunch -ne '1' -or
    $r.ActiveAfterObservations -ne '1' -or $r.SessionValidated -ne '1' -or $r.PriorValidated -ne '1' -or
    $r.First -ne '1' -or $r.Passed -ne '1' -or $r.Saved -ne '1' -or $r.Invalidated -ne '1' -or
    $r.ValidatedHeldOutVertices -ne '11' -or $r.ValidatedLiveAnchors -ne '7' -or
    $r.MaxValidatedMilliPx -ne '210' -or $r.ExactValidated -ne '1' -or
    $r.AuthorizesReplay -ne 'False' -or $r.SavedMs) {throw "Template attribution failed $r"}
$details=Join-Path $out 'test56-template-pairs.csv'
if ((Import-Csv -LiteralPath $details).Samples -ne '6') {throw 'Missing template pair summary'}
@('Generation=56','Rendering56=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,True,True,True,Complete") | Set-Content $capture
if ((Read-TemplateFixture46).FileStatus -ne 'Invalid' -or (Test-Path $details)) {throw 'Clean inherited learning data'}
@($head,$inventory,$prior,$miss) | Set-Content $raw -Encoding ASCII
$r=Read-TemplateFixture46
if ($r.PriorValidated -ne '1' -or $r.Miss -ne '1' -or $r.ValidatedHeldOutVertices -ne '5' -or
    $r.AuthorizesReplay -ne 'False' -or $r.SavedMs) {throw "Clean template verification failed $r"}
foreach ($bad in @($prior,$miss.Replace('Miss','Saved'),$miss.Replace(',1,0',',0,0'),($miss+'0'))) {
    @($head,$inventory,$prior,$bad) | Set-Content $raw -Encoding ASCII
    if ((Read-TemplateFixture46).FileStatus -ne 'Invalid' -or (Test-Path $details)) {throw "Invalid readback accepted $bad"}
}
@($head,$inventory) | Set-Content $raw -Encoding ASCII
if ((Read-TemplateFixture46).FileStatus -ne 'InventoryOnly') {throw 'Clean inventory only should not imply a match'}
[IO.File]::Delete($raw)
if ((Read-TemplateFixture46).FileStatus -ne 'Missing') {throw 'Missing evidence reported as a hit'}
Write-Host 'Test 56 verified template provenance, cross-launch validation, invalidation and strict observation limits.'
