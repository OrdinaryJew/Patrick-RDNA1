param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test50 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'independent pose audit'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw="$out\patrick-pose48.txt"
$report="$out\test50-pose.csv"
$methods="$out\test50-pose-methods.csv"
$check="$PSScriptRoot\Pose48.ps1"
$pair='443890ea4e874255,af0cbb33fc5c402f'
$one="1767225600001,1,0000000000000001,$pair,56"
$two="1767225600002,2,0000000000000002,$pair,56"
$three="1767225600003,3,0000000000000003,$pair,56"
$past="1767225780000,4,0000000000000004,$pair,56"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,2,0'
$ok='Prior,Validated,9,3,6,6,0,1,1,1,1,2,0'
$rootHeader='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Loaded,Lookup,Link,Layouts,Start,Offset,Width,Triangles,PreparedBytes,Skipped'
$loaded='0,0,0000000000000000,0000000000000000,0000000000000000,0,0,1,Inventory,Open,0,0,0,0,0,0,0'
$confirmed='9,1,Confirmed,None,0,0,0,0,3,474,0'
@($rootHeader,$loaded,"$one,$confirmed","$two,$confirmed","$three,9,1,NotIndexed,None,0,0,0,0,0,0,0","$past,$confirmed") |
    Set-Content "$out\patrick-roots47.txt" -Encoding ASCII
function Set-ProjectionMode50([string]$Mode) {
    $miss=if ($Mode -eq 'Diagnostic') { 'Learning,First' } else { 'Prior,Miss' }
    @($head,$inventory,"$one,$ok","$two,$ok","$three,$miss,9,0,0,0,0,0,0,0,0,2,0","$past,$ok") |
        Set-Content "$out\patrick-templates46.txt" -Encoding ASCII
    @('Generation=50','Rendering50=Candidate',"CaptureMode=$Mode","ProfileGpu=$($Mode -eq 'Diagnostic')") |
        Set-Content "$out\active-profile.txt"
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,$Mode,True,True,True,Complete") |
        Set-Content "$out\test50-capture.csv"
    & "$PSScriptRoot\Templates.ps1" -Output $out
    & "$PSScriptRoot\Roots.ps1" -Output $out
}
Set-ProjectionMode50 'Clean'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Confirmed,HeapBytes,DeviceBytes,Sources,Training,Prior,PriorPasses,Trials,Passes,Unique,Site,Method,Moving,BestPpm,BestMilliPx,BestDepthPpb,Saved,Skipped'
$a="$one,9,1,480,64,82,0,4,1,4,1,1,201,2,4,2,14,100,0,0"
$b="$two,9,1,0,64,1,0,3,2,3,2,0,0,0,3,1,22,400,0,0"
$c="$three,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"
$d="$past,9,1,0,64,1,0,1,1,1,1,1,1,4,1,2,33,22,0,0"
@($header,$a,$b,$c,$d) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$r=Import-Csv $report
$details=@(Import-Csv $methods)
if ($r.Samples -ne '3' -or $r.Confirmed -ne '2' -or $r.TestedDraws -ne '2' -or $r.Trials -ne '7' -or
    $r.Passes -ne '3' -or $r.PassedDraws -ne '2' -or $r.PassedVertices -ne '18' -or $r.AmbiguousDraws -ne '1' -or
    $r.UniquePriorDraws -ne '1' -or $r.UniquePriorVertices -ne '9' -or $r.UniquePriorTriangles -ne '3' -or
    $r.AuthorizesReplay -ne 'False' -or $r.SavedMs -or $r.Skipped -ne '0' -or $details.Count -ne 1 -or
    $details[0].InputKind -ne 'Composed' -or $details[0].Method -ne '2') { throw 'Incorrect projection totals or scope' }
function Assert-NoPose48 {
    & $check -Output $out
    if ((Test-Path $report) -or (Test-Path $methods)) {throw 'Invalid projection report accepted'}
}
$badRows=@($b,$a.Replace($one,$one.Replace('1767225600001,','1767225600009,')),$a.Replace(',9,1,480,',',9,0,480,'),
    $a.Replace(',201,2,',',201,3,'),$a.Replace(',201,2,',',999,2,'),$a.Replace(',14,100,',',251,100,'),
    $a.Replace(',14,100,',',14,10001,'),$a.Replace(',82,0,4,1,',',82,0,4,2,'),$a.Replace(',82,0,4,1,',',82,1,4,1,'),
    $a.Replace(',100,0,0',',100,0,1'),($a+',0'))
foreach ($bad in $badRows) {
    if ($bad -ceq $a) { throw 'Malformed-row fixture failed to change a field' }
    @($header,$bad,$b,$c,$d) | Set-Content $raw -Encoding ASCII
    Assert-NoPose48
}
@($header,$a,$b,$c) | Set-Content $raw -Encoding ASCII
Assert-NoPose48
Set-ProjectionMode50 'Diagnostic'
$train="$one,9,1,480,64,82,2,0,0,0,0,0,0,0,0,0,0,0,1,0"
$session="$two,9,1,0,64,1,0,0,0,3,1,1,1,4,3,3,32,2600,0,0"
@($header,$train,$session,$c,$d) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$r=Import-Csv $report
if ($r.Training -ne '2' -or $r.Saved -ne '1' -or $r.UniqueDraws -ne '1' -or
    $r.PriorPassedDraws -ne '0' -or $r.UniquePriorDraws -ne '0' -or $r.TestedDraws -ne '1') {
    throw 'Training or same-session validation counted as cross-launch proof'
}
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,False,False,False,Partial") |
    Set-Content "$out\test50-capture.csv"
Assert-NoPose48
Write-Host 'Test 50 verified independent predictions, ambiguous and prior fits, capture boundaries and invalid rows.'
