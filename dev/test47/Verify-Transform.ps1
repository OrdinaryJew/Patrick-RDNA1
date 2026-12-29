param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test47 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'held out projections'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-transform44.txt'
$dest=Join-Path $out 'test47-transform.csv'
$capture=Join-Path $out 'test47-capture.csv'
$profile=Join-Path $out 'active-profile.txt'
@('Generation=47','Rendering47=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content $profile
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content $capture
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Dword,Block,Anchor,Status,Vertices,ChangedMask,SameAttributes,SamePositions,UniformDelta,XyzExact,XyzNear,MatrixNear,ColumnNear,FitHeldOut,FitNear,Conflicted,AuthorizesReplay'
$pair='f5267481806849cf,61d47169dce53a3b'
function New-Triple44($When,$Serial,$Values) {
    $hex=([long]$Serial).ToString('x16')
    foreach ($anchor in 'Input','Shape','Attribute') { "$When,$Serial,$hex,$pair,64,8,0,$anchor,$Values" }
}
function Get-Trials44 {
    & "$PSScriptRoot\Transform.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
$first=@(New-Triple44 '1767225600000' 1 'First,3,0,0,0,0,0,0,0,0,0,0,0,0')
$sample='Compared,3,28672,1,0,1,1,1,0,1,1,1,0,0'
$valid=@(New-Triple44 '1767225600010' 5 $sample)
$conflict=@(New-Triple44 '1767225600020' 6 'Compared,3,28672,1,0,1,1,1,0,1,1,1,1,0')
$stationary=@(New-Triple44 '1767225600030' 7 'Compared,3,28672,1,1,0,0,1,0,0,1,1,0,0')
$end=@(New-Triple44 '1767225780000' 8 $sample)
$missing="1767225600040,9,0000000000000009,$pair,64,8,0,Input,Missing,0,0,0,0,0,0,0,0,0,0,0,0,0"
@($head)+$first+$valid+$conflict+$stationary+$end+@($missing) | Set-Content -LiteralPath $raw -Encoding ASCII
$rows=@(Get-Trials44)
$a=@($rows | Where-Object Anchor -ceq 'Input')
if ($rows.Count -ne 3 -or $a.Count -ne 1 -or $a[0].FileStatus -cne 'Sampled' -or
    $a[0].Samples -cne '5' -or $a[0].Missing -cne '1' -or $a[0].First -cne '1' -or
    $a[0].Compared -cne '3' -or $a[0].SamePositions -cne '1' -or $a[0].PositionOnly -cne '2' -or
    $a[0].PositionOnlyClean -cne '1' -or $a[0].Conflicted -cne '1' -or $a[0].CleanVertices -cne '3' -or
    $a[0].ChangedWordUnion -cne '28672' -or $a[0].XyzExact -cne '1' -or $a[0].XyzNear -cne '1' -or
    $a[0].FitHeldOut -cne '1' -or $a[0].FitNear -cne '1' -or $a[0].AuthorizesReplay -cne 'False') {
    throw 'Mixed projection trials, stationary matches, contradictory evidence or out-of-window samples'
}
# A second matrix block must remain distinct from the first.
$two=@($valid | ForEach-Object { $_.Replace($pair,'674baed2c9ef9873,86077023d6c1ec62').Replace(',8,0,',',32,0,') })
$block=@($two | ForEach-Object { $_.Replace(',32,0,',',32,1,') })
@($head)+$two+$block | Set-Content -LiteralPath $raw -Encoding ASCII
if (@(Get-Trials44).Count -ne 6) { throw 'Mixed two matrix blocks' }
foreach ($bad in $valid[0].Replace('Input','Attribute'),$valid[0].Replace('28672','65536'),
    $valid[0].Replace('28672','1'),$valid[0].Replace('Compared,3','Compared,129'),
    $valid[0].Replace(',8,0,',',24,0,'),($valid[0] -replace ',0$',',1'),($valid[0] -replace ',1,1,0,0$',',0,1,0,0')) {
    @($head)+$first+@($bad,$valid[1],$valid[2]) | Set-Content -LiteralPath $raw -Encoding ASCII
    $r=@(Get-Trials44)
    if ($r.Count -ne 1 -or $r[0].FileStatus -cne 'Invalid' -or $r[0].Samples -cne '0') { throw 'Accepted invalid projection record' }
}
@($head)+$first+@($valid[0]) | Set-Content -LiteralPath $raw -Encoding ASCII
if ((Get-Trials44).FileStatus -cne 'Invalid') { throw 'Accepted a partial anchor group' }
@($head)+$valid+$valid | Set-Content -LiteralPath $raw -Encoding ASCII
if ((Get-Trials44).FileStatus -cne 'Invalid') { throw 'Accepted a duplicate command' }
[IO.File]::WriteAllText($raw,((@($head)+$valid) -join [Environment]::NewLine))
if ((Get-Trials44).FileStatus -cne 'Invalid') { throw 'Accepted a truncated projection file' }
[IO.File]::Delete($raw)
if ((Get-Trials44).FileStatus -cne 'Missing') { throw 'Treated a missing projection file as a zero' }
@('Generation=47','Rendering47=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content $profile
& "$PSScriptRoot\Transform.ps1" -Output $out
if ([IO.File]::Exists($dest)) { throw 'Kept a stale diagnostic in a clean run' }
