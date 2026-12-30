param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test49 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'local coordinate validation'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-motion45.txt'
$dest=Join-Path $out 'test49-motion.csv'
$capture=Join-Path $out 'test49-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=49','Rendering49=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay'
$pair='443890ea4e874255,af0cbb33fc5c402f'
$initial="1767225600000,1,0000000000000001,$pair,56,None,First,9,0,0,0,0,0,0,0,0,0"
$exact="1767225600001,2,0000000000000002,$pair,56,Attribute,Compared,9,3,6,6,1,1,1,1,0,0"
$moved="1767225600002,3,0000000000000003,$pair,56,Attribute,Compared,9,4,5,5,0,1,1,1,115,0"
$depth="1767225600003,4,0000000000000004,$pair,56,Attribute,Compared,9,4,5,5,0,0,1,0,0,0"
$shape="1767225600004,5,0000000000000005,$pair,56,Shape,Compared,9,3,6,6,0,0,0,0,8400,0"
$small="1767225600005,6,0000000000000006,$pair,56,Attribute,Few,4,0,0,0,0,0,0,0,0,0"
$late="1767225780000,7,0000000000000007,$pair,56,Attribute,Compared,9,3,6,6,1,1,1,1,0,0"
function Get-Motion45 {
    & "$PSScriptRoot\Motion.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
@($head,$initial,$exact,$moved,$depth,$shape,$small,$late) | Set-Content $raw -Encoding ASCII
$r=@(Get-Motion45)
$a=@($r | Where-Object Reference -ceq 'Attribute')
if ($r.Count -ne 3 -or $a.Count -ne 1 -or $a[0].Samples -cne '4' -or $a[0].FileStatus -cne 'Sampled' -or
    $a[0].Planar -cne '1' -or $a[0].Volume -cne '2' -or $a[0].HeldOutVertices -cne '16' -or
    $a[0].Compared -cne '3' -or $a[0].QuarterPixelDepth -cne '2' -or $a[0].LiveAnchors -cne '11' -or
    $a[0].Exact -cne '1' -or $a[0].NearAndQuarterPixel -cne '2' -or $a[0].PassingHeldOutVertices -cne '11' -or
    $a[0].MaxMilliPx -cne '115' -or $a[0].Few -cne '1' -or $a[0].AuthorizesReplay -cne 'False') {
    throw 'Motion trial mixed references, training vertices, depth failures or manual windows'
}
foreach ($bad in $exact,($moved -replace ',0$',',1'),$moved.Replace(',115,',',251,'),$moved.Replace('9,4,5,5','9,4,5,4'),
    $moved.Replace('9,4,5,5','9,4,4,4'),$moved.Replace('Attribute','None'),$moved.Replace('af0c','0000'),
    $moved.Replace('0,1,1,1,115','0,1,0,1,115'),$moved.Replace('0,1,1,1,115','1,1,1,1,115'),
    $moved.Replace('56,Attribute','57,Attribute'),$small.Replace(',4,0,0,0,',',4,1,0,0,')) {
    @($head,$exact,$bad) | Set-Content $raw -Encoding ASCII
    $r=@(Get-Motion45)
    if ($r.Count -ne 1 -or $r[0].FileStatus -cne 'Invalid' -or $r[0].Samples) {
        throw "Malformed, ambiguous or unqualified motion measurement accepted $bad"
    }
}
[IO.File]::WriteAllText($raw,"$head`n$exact")
if ((Get-Motion45).FileStatus -cne 'Invalid') { throw 'Truncated motion measurement accepted' }
[IO.File]::Delete($raw)
if ((Get-Motion45).FileStatus -cne 'Missing') { throw 'Missing motion measurements scored' }
@('Generation=49','Rendering49=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& "$PSScriptRoot\Motion.ps1" -Output $out
if ([IO.File]::Exists($dest)) { throw 'Clean run retained diagnostic motion data' }
Write-Host 'Test 49 verified held-out clip reconstruction, anchor and depth accounting, and receipt isolation.'
