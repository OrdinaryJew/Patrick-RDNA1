param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test57 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'control 55'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Control55.ps1'
$raw=Join-Path $out 'patrick-control55.txt'
$summary=Join-Path $out 'test57-control.csv'
$models=Join-Path $out 'test57-control-models.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};DeviceRows53=@{}
    Receipts52=@{};Surface52=@{};Raster52=@{}}
$layers=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,Skipped')
$rows=@($layers[0].Replace('Skipped','NearX,NearY,NearW,Opposite,Skipped'))
$exact='1,2,2,0,0,0,0,0,1,3,3,3,0,1,3,3,3,1,0'
$near='1,2,2,0,0,0,0,0,1,3,3,2,10,1,3,3,3,1,0'
$miss='1,2,2,0,0,0,0,0,1,3,2,1,11,1,2,3,3,1,0'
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
    $set=[ordered]@{Packed=$miss;Repeat=$exact;LivePosition=$near;LiveFields=$near;Analytic=$near}
    switch ($i) {
        1 { $set.LiveFields=$miss }
        2 { $set.LivePosition=$miss }
        3 { $set.Analytic=$miss }
        4 { $set.LivePosition=$miss; $set.LiveFields=$miss; $set.Analytic=$miss }
        5 { $set.Packed=$near; $set.Analytic=$depth }
        6 { $set.Repeat=$near } # Near alone never validates the trial.
        7 { $set.Repeat=$depth }
        8 { $set.LiveFields=$depth; $set.Analytic=$miss }
        9 { $set.Packed=$near }
    }
    if ($i -eq 10) { continue } # missing layers
    foreach ($name in 'Packed','Affine') {
        $base=$set.Packed.Split(',')[0..13] -join ','
        $layers+="$id,4,$name,$base,0"
    }
    if ($i -eq 9) { continue } # missing controls
    foreach ($name in $set.Keys) { $rows+="$id,4,$name,$($set[$name])" }
}
$layers | Set-Content -LiteralPath "$out\patrick-layers54.txt" -Encoding ASCII
& "$PSScriptRoot\Layers54.ps1" -Output $out -Validated51 $valid
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
$firstTrial=$valid.Trials55[$rows[1].Split(',')[2]]
if ($valid.Trials55.Count -ne 9 -or $firstTrial.Count -ne 5 -or $firstTrial.Analytic[9] -cne 'Analytic') {
    throw 'Missing verified trials for the perspective comparison'
}
$r=Import-Csv -LiteralPath $summary
if ($r.CoveredCrops -ne '10' -or $r.Admitted -ne '6' -or $r.MissingLayers -ne '1' -or
    $r.MissingControls -ne '1' -or $r.RepeatFailed -ne '2' -or $r.ReferencePixels -ne '12' -or
    $r.Opposite -ne '6' -or $r.Multilayer -ne '6' -or $r.MatchedGeometry -ne '4' -or
    $r.ComparableFragments -ne '12' -or $r.PackedComparableNear -ne '8' -or
    $r.LivePositionComparableNear -ne '10' -or $r.LiveFieldsComparableNear -ne '10' -or
    $r.PackedFieldMisses -ne '4' -or $r.OnlyPositionRestored -ne '1' -or $r.OnlyFieldsRestored -ne '1' -or
    $r.EitherRestored -ne '1' -or $r.NeitherRestored -ne '1' -or $r.PackedFull -ne '1' -or
    $r.AnalyticFull -ne '2' -or $r.AnalyticGained -ne '2' -or $r.AnalyticLost -ne '1' -or
    $r.AnalyticAtProbe -ne '2' -or $r.RepeatedAnalyticModels -ne '1' -or
    $r.AnalyticGeometryMisses -ne '1' -or $r.AnalyticMaxPpm -ne '11' -or
    $r.AnalyticNearX -ne '15' -or $r.AnalyticNearY -ne '18' -or $r.AnalyticNearW -ne '18' -or
    $r.AuthorizesReplay -ne 'False' -or $r.SavedMs) { throw "Control population or attribution failed $r" }
$m=Import-Csv -LiteralPath $models | Where-Object Model -eq '12'
if ($m.RepeatedAnalytic -ne 'True' -or $m.FullEpochs -ne '2' -or $m.AnalyticWithVertexCheck -ne '2') {
    throw 'Expected two independent analytic matches'
}
function Assert-RejectedControls55 {
    & $check -Output $out -Validated51 $valid
    if ($valid.ContainsKey('Trials55')) { throw 'Rejected controls survived for the perspective comparison' }
    if ((Test-Path -LiteralPath $summary) -or (Test-Path -LiteralPath $models)) { throw 'Invalid control data accepted' }
}
# Disallow duplicate identities, changed baseline, impossible intersections,
# false opposite-winding counts, missing methods, truncation and Clean.
foreach ($bad in $rows[2],($rows[1].Replace($miss,$near)),($rows[1].Replace(',12,4,',',13,4,')),
    ($rows[1].Replace(',2,3,3,1,0',',3,3,3,1,0')),($rows[1].Replace(',2,3,3,1,0',',2,3,3,2,0')),
    ($rows[1].Replace(',2,3,3,1,0',',1,3,3,1,0')),($rows[1] -replace ',0$',',1')) {
    $copy=$rows.Clone(); $copy[1]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedControls55
}
$rows[0..4] | Set-Content -LiteralPath $raw -Encoding ASCII
Assert-RejectedControls55
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedControls55
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
$valid.Mode='Clean'
Assert-RejectedControls55
Write-Host 'Verified repeated reference, paired substitutions, analytic matches, shared geometry and rejection of incomplete controls.'
