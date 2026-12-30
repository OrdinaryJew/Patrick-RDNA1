param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'source lookup'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-templates46.txt'
$dest=Join-Path $out 'test61-roots.csv'
$capture=Join-Path $out 'test61-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=61','Rendering61=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,2,0'
$pair='443890ea4e874255,af0cbb33fc5c402f'
$previous="1767225600001,1,0000000000000001,$pair,56,Prior,Validated,9,3,6,6,0,1,1,1,1,2,0"
$observed="1767225600002,2,0000000000000002,$pair,56,Prior,Miss,9,0,0,0,0,0,0,0,0,2,0"
@($head,$inventory,$previous,$observed) | Set-Content -LiteralPath $raw -Encoding ASCII
& "$PSScriptRoot\Templates.ps1" -Output $out
$side=Join-Path $out 'patrick-roots47.txt'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Loaded,Lookup,Link,Layouts,Start,Offset,Width,Triangles,PreparedBytes,Skipped'
$loaded='0,0,0000000000000000,0000000000000000,0000000000000000,0,0,1,Inventory,Open,0,0,0,0,0,0,0'
$confirmed="1767225600001,1,0000000000000001,$pair,56,9,1,Confirmed,None,0,0,0,0,3,474,0"
$miss="1767225600002,2,0000000000000002,$pair,56,9,1,NotIndexed,None,0,0,0,0,0,0,0"
@($header,$loaded,$confirmed,$miss) | Set-Content -LiteralPath $side -Encoding ASCII
& "$PSScriptRoot\Roots.ps1" -Output $out
$a=Import-Csv -LiteralPath $dest
if ($a.Confirmed -ne '1' -or $a.Selected -ne '1' -or $a.Samples -ne '2' -or $a.ConfirmedTriangles -ne '3' -or
    $a.ConfirmedVertices -ne '9' -or $a.AuthorizesReplay -ne 'False' -or $a.SavedMs) {throw 'Invalid source lookup totals'}
foreach ($bad in @($confirmed,$miss.Replace('NotIndexed','Confirmed'),($miss+'1'),$miss.Replace('None','Linked'),$miss.Replace('00000002,','00000003,'))) {
    @($header,$loaded,$confirmed,$bad) | Set-Content -LiteralPath $side -Encoding ASCII
    & "$PSScriptRoot\Roots.ps1" -Output $out
    if (Test-Path $dest) {throw 'Unexpected source match from conflicting records'}
}
@('Generation=61','Rendering61=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@($head,$inventory,$previous) | Set-Content -LiteralPath $raw -Encoding ASCII
& "$PSScriptRoot\Templates.ps1" -Output $out
@($header,$loaded,$confirmed.Replace('Confirmed,None,0,0,0,0,3,474','NotIndexed,Linked,1,128,0,4,0,0')) | Set-Content -LiteralPath $side -Encoding ASCII
& "$PSScriptRoot\Roots.ps1" -Output $out
$a=Import-Csv -LiteralPath $dest
if ($a.NewLinks -ne '1' -or $a.Selected -ne '0' -or $a.SingleLayout -ne '1' -or
    (Import-Csv "$out\test61-layouts.csv").ComponentBytes -ne '4') {throw 'Source link or layout missing'}
Write-Host 'Test 61 prior lookup, independent template checks, layout aggregation and false positives verified.'
