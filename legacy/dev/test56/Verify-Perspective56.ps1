param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test56 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'perspective 56'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Perspective56.ps1'
$raw=Join-Path $out 'patrick-perspective56.txt'
$summary=Join-Path $out 'test56-perspective.csv'
$models=Join-Path $out 'test56-perspective-models.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};DeviceRows53=@{}
    Receipts52=@{};Surface52=@{};Raster52=@{}}
$layers=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,Skipped')
$controls=@($layers[0].Replace('Skipped','NearX,NearY,NearW,Opposite,Skipped'))
$rows=@($controls[0])
$exact='1,2,2,0,0,0,0,0,1,3,3,3,0,1,3,3,3,1,0'
$near='1,2,2,0,0,0,0,0,1,3,3,2,10,1,3,3,3,1,0'
$miss='1,2,2,0,0,0,0,0,1,3,2,1,11,1,2,3,3,1,0'
$zero='1,2,2,0,0,0,0,0,1,3,0,0,2000000,0,0,0,0,1,0'
$depth='1,2,2,0,0,0,1,0,1,3,3,3,0,0,3,3,3,1,0'
foreach ($i in 1..11) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 11) { $start+180000 } else { $start+$i-1 }
    $model=if ($i -le 2) { 12 } else { 13 }
    $id="$tick,$i,$k,f5267481806849cf,61d47169dce53a3b,64,9,$model"
    $valid.Device[$k]="$id,Prior,Scored,4,1,1,1,896,1".Split(',')
    $valid.DeviceRows53[$k]="$id,Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0".Split(',')
    $valid.Receipts52[$k]=$valid.DeviceRows53[$k]
    $valid.Surface52[$k]="$id,4,1,1,7,7,0,Front,3,1,1,0".Split(',')
    $valid.Raster52[$k]=@{Overview="$id,4,Overview,3,3,0,0,0,0,0,0".Split(',')
        NativeCrop="$id,4,NativeCrop,2,2,0,0,0,0,1,0".Split(',')}
    if ($i -eq 10) {
        $valid.Raster52[$k].NativeCrop="$id,4,NativeCrop,0,0,0,0,0,0,0,0".Split(',')
        continue
    }
    $prior=[ordered]@{Packed=$miss;Repeat=$exact;LivePosition=$near;LiveFields=$near;Analytic=$zero}
    $set=[ordered]@{LiveReciprocal=$zero;LiveDirect=$near;LiveSplit=$exact
        GeneratedDirect=$miss;GeneratedSplit=$near;GeneratedW=$miss}
    switch ($i) {
        3 { $set.GeneratedSplit=$miss; $set.GeneratedDirect=$near }
        4 { $prior.Packed=$near; $set.GeneratedDirect=$depth; $set.GeneratedSplit=$miss }
        5 { $set.LiveDirect=$depth }
        6 { $valid.Surface52[$k][10]='0'; $valid.DeviceRows53[$k][14]='0'; $set.GeneratedDirect=$near }
        7 { $prior.Repeat=$near }
    }
    $base=$prior.Packed.Split(',')[0..13] -join ','
    foreach ($name in 'Packed','Affine') { $layers+="$id,4,$name,$base,0" }
    if ($i -eq 8) { continue }
    foreach ($name in $prior.Keys) { $controls+="$id,4,$name,$($prior[$name])" }
    if ($i -eq 9) { continue }
    foreach ($name in $set.Keys) { $rows+="$id,4,$name,$($set[$name])" }
}
$layers | Set-Content -LiteralPath "$out\patrick-layers54.txt" -Encoding ASCII
$controls | Set-Content -LiteralPath "$out\patrick-control55.txt" -Encoding ASCII
& "$PSScriptRoot\Layers54.ps1" -Output $out -Validated51 $valid
& "$PSScriptRoot\Control55.ps1" -Output $out -Validated51 $valid
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
$results=@{}
foreach ($r in (Import-Csv -LiteralPath $summary)) { $results[$r.Method]=$r }
$split=$results.GeneratedSplit; $direct=$results.GeneratedDirect
if ($results.Count -ne 8 -or $split.Admitted -ne '6' -or $split.EmptyCrops -ne '1' -or $split.CoveredCrops -ne '9' -or
    $split.MissingControls -ne '1' -or $split.MissingSets -ne '1' -or $split.RepeatFailed -ne '1' -or
    $split.ComparableCrops -ne '4' -or $split.ComparableFragments -ne '12' -or $split.ComparableNear -ne '11' -or
    $split.WinsVsPacked -ne '3' -or $split.ComparableNearW -ne '12' -or $split.ComparableNearX -ne '11' -or
    $split.GeneratedFull -ne '3' -or $split.GeneratedAtProbe -ne '3' -or $split.FullLost -ne '1' -or
    $split.FullGained -ne '3' -or $split.StaticMisses -ne '1' -or $split.RepeatedModels -ne '1' -or
    $split.BothMatch -ne '4' -or $split.PartnerMatches -ne '6' -or $split.FieldAndGeometryMatches -ne '4' -or
    $split.SavedMs -or $split.Skipped -ne '0' -or $split.AuthorizesReplay -ne 'False' -or
    $direct.GeometryMisses -ne '1' -or $direct.GeneratedFull -ne '1' -or $direct.BothMatch -ne '2' -or
    $direct.PartnerMatches -ne '5' -or $results.LiveSplit.FieldAndGeometryMatches -ne '6' -or
    $results.LiveSplit.GeneratedFull -ne '0' -or $results.LiveSplit.RepeatedModels -ne '0' -or
    $results.Analytic.NearW -ne '0' -or $results.LiveReciprocal.NearW -ne '0' -or
    $results.GeneratedW.LivePartner -or $results.GeneratedW.NearX -ne '12' -or $results.GeneratedW.NearW -ne '18') {
    throw "Perspective controls or population failed $split $direct"
}
$m=Import-Csv -LiteralPath $models | Where-Object { $_.Method -eq 'GeneratedSplit' -and $_.Model -eq '12' }
if ($m.RepeatedFull -ne 'True' -or $m.FullEpochs -ne '2' -or $m.WithVertexCheck -ne '2') {
    throw 'Expected repeated generated split observations'
}
function Assert-RejectedPerspective56 {
    & $check -Output $out -Validated51 $valid
    if ((Test-Path -LiteralPath $summary) -or (Test-Path -LiteralPath $models)) { throw 'Invalid perspective data accepted' }
}
foreach ($bad in $rows[3],($rows[2].Replace(',12,4,',',13,4,')),($rows[2].Replace(',3,3,3,1,0',',2,3,3,1,0')),
    ($rows[2].Replace(',3,3,3,1,0',',3,3,3,2,0')),($rows[2].Replace(',3,3,3,1,0',',3,3,3,0,0')),
    ($rows[2].Replace('LiveDirect','Analytic')),($rows[2] -replace ',0$',',1')) {
    $copy=$rows.Clone(); $copy[2]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedPerspective56
}
$rows[0..5] | Set-Content -LiteralPath $raw -Encoding ASCII
Assert-RejectedPerspective56
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedPerspective56
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
$valid.Mode='Clean'
Assert-RejectedPerspective56
Write-Host 'Verified matched perspective controls, independent generated draws, missing and failed observations, and live-input exclusion.'
