param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
& "$PSScriptRoot\Verify-Input57.ps1" -Root $Root -FootprintSeed57
$out=Join-Path $Root 'footprint 57'
$run=Join-Path $PSScriptRoot 'Footprint57.ps1'
$raw=Join-Path $out 'patrick-footprint57.txt'
$summary=Join-Path $out 'test58-footprint.csv'
$detail=Join-Path $out 'test58-footprint-models.csv'
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Reference,Generated,Lost,Added,Common,FacingMismatch,DepthMismatch,FieldMismatch,FieldUnknown,ExactFields,Full,Skipped')
$ok='Compared,10,10,0,0,10,0,0,0,0,9,1,0'
$empty='Empty,0,0,0,0,0,0,0,0,0,0,0,0'
foreach ($i in 2..5) {
    $tick=1767225600000L+$i
    $id=$i.ToString('x16')
    $state=if ($i -ge 4) { $empty } else { $ok }
    $rows+="$tick,$i,$id,e2bfb4680f41ceec,3c62430c3db42328,24,8,4,1,$state"
}
$rows | Set-Content $raw -Encoding ASCII
& $run -Output $out
$r=Import-Csv $summary
$m=Import-Csv $detail
if ($r.Predictions -ne '4' -or $r.RepeatedModels -ne '1' -or $r.RepeatedFilterModels -ne '1' -or
    $m.RepeatedCoverage -ne 'True' -or $m.MatchEpochs -ne '2' -or $m.Reference -ne '20' -or
    $m.Empty -ne '2' -or $m.ExactFields -ne '18' -or $m.InputRisk -ne '2' -or $m.BothCopiesMatch -ne '2' -or
    $m.AuthorizesReplay -ne 'False' -or $m.VerifiedRoad -ne 'False' -or $m.SavedMs -or $m.Skipped -ne '0') {
    throw "Coverage, filter join or risk accounting failed $m"
}
$shared=@{}
foreach ($name in 'Anchor56','Input57','Footprint57') {
    & "$PSScriptRoot\$name.ps1" -Output $out -Validated57 $shared
}
$reused=Import-Csv $detail
if ($reused.RepeatedWithFilter -ne 'True' -or $reused.CoveredMatch -ne '2') { throw 'Shared report join failed' }
$shared.Output='different capture'
& $run -Output $out -Validated57 $shared
if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Reused a foreign capture' }
foreach ($failure in 'Compared,11,10,1,0,10,0,0,0,0,9,0,0','Compared,10,10,0,0,10,0,1,0,0,9,0,0',
    'Compared,10,10,0,0,10,0,0,0,1,9,0,0','Compared,10,10,0,0,10,0,0,1,0,9,0,0') {
    $copy=$rows.Clone(); $copy[3]=$copy[3].Replace($empty,$failure)
    $copy | Set-Content $raw -Encoding ASCII
    & $run -Output $out
    $m=Import-Csv $detail
    if ($m.GridPassFailed -ne '1' -or $m.RepeatedCoverage -ne 'False') { throw 'Grid concealed a pixel mismatch' }
}
$rows[0..3] | Set-Content $raw -Encoding ASCII
& $run -Output $out
$m=Import-Csv $detail
if ($m.Missing -ne '1' -or $m.RepeatedCoverage -ne 'False') { throw 'Missing evidence credited' }
function Assert-RejectedFootprint57 {
    & $run -Output $out
    if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Invalid footprint data accepted' }
}
foreach ($bad in '1=3','2=0000000000000001','5=48','7=3','8=4','9=Limited','10=9','11=11','12=1','14=11','15=1','16=1','17=2','18=1','19=11','20=0','21=1') {
    $copy=$rows.Clone(); $f=$copy[1].Split(','); $index,$v=$bad.Split('='); $f[[int]$index]=$v
    $copy[1]=$f -join ','
    $copy | Set-Content $raw -Encoding ASCII
    Assert-RejectedFootprint57
}
($rows+$rows[2]) | Set-Content $raw -Encoding ASCII
Assert-RejectedFootprint57
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedFootprint57
$rows | Set-Content $raw -Encoding ASCII
[IO.File]::Delete("$out\patrick-input57.txt")
& $run -Output $out
$m=Import-Csv $detail
if ($m.MissingInput -ne '2' -or $m.RepeatedWithFilter -ne 'False' -or $m.RepeatedCoverage -ne 'True') { throw 'Missing input audit confused with pixel evidence' }
'CaptureMode=Clean' | Set-Content "$out\active-profile.txt" -Encoding ASCII
Assert-RejectedFootprint57
Write-Host 'Verified pixel coverage, depth, field and input joins, contradictions and empty observations.'
