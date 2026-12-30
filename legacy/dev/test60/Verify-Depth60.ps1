param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'depth 60'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Depth60.ps1'
$raw=Join-Path $out 'patrick-depth60.txt'
$summary=Join-Path $out 'test60-depth.csv'
$models=Join-Path $out 'test60-depth-models.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};DeviceRows53=@{}
    Receipts52=@{};Surface52=@{};Raster52=@{}}
$layers=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,Skipped')
$controls=@($layers[0].Replace('Skipped','NearX,NearY,NearW,Opposite,Skipped'))
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Fragments,ExactDepth,Single,Equal,Close,Separated,OrderMismatch,ZAligned,Other,Unknown,CenterLayers,CenterAligned,Skipped')
$repeat='1,2,2,0,0,0,0,0,1,3,3,3,0,1,3,3,3,1,0'
$near='1,2,2,0,0,0,0,0,1,3,3,2,10,1,3,3,3,1,0'
# Even a failed field comparison must allow independent position scoring.
$miss='1,2,2,0,0,0,0,0,1,3,2,1,11,1,2,3,3,1,0'
$exact='2,2,0,0,0,0,0,3,3,1,1,0,0,0,3,0,0,2,2,0'
$approx='2,2,0,0,0,0,0,3,2,1,0,1,0,0,3,0,0,2,2,0'
foreach ($i in 1..17) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 17) { $start+180000 } else { $start+$i-1 }
    $model=if ($i -le 2) { 12 } elseif ($i -le 4) { 13 } elseif ($i -le 14) { 14 } else { 15 }
    $epoch=if ($i -eq 4) { 3 } else { $i }
    $id="$tick,$epoch,$k,f5267481806849cf,61d47169dce53a3b,64,9,$model"
    $valid.Device[$k]="$id,Prior,Scored,4,1,1,1,896,1".Split(',')
    $valid.DeviceRows53[$k]="$id,Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0".Split(',')
    $valid.Receipts52[$k]=$valid.DeviceRows53[$k]
    $valid.Surface52[$k]="$id,4,1,1,7,7,0,Front,3,1,1,0".Split(',')
    $valid.Raster52[$k]=@{Overview="$id,4,Overview,3,3,0,0,0,0,0,0".Split(',')
        NativeCrop="$id,4,NativeCrop,2,2,0,0,0,0,1,0".Split(',')}
    if ($i -eq 14) {
        $valid.Raster52[$k].NativeCrop="$id,4,NativeCrop,0,0,0,0,0,0,0,0".Split(',')
        continue
    }
    $prior=[ordered]@{Packed=$miss;Repeat=$repeat;LivePosition=$near;LiveFields=$near;Analytic=$miss}
    $measure=$exact
    switch ($i) {
        3 { $measure=$approx }
        4 { $measure='2,2,0,0,0,0,0,3,3,1,0,0,1,0,2,1,0,2,1,0' }
        5 { $measure='2,2,0,0,0,0,0,3,2,1,1,0,0,1,3,0,0,2,2,0' }
        6 { $measure='2,2,0,0,0,1,0,3,1,1,0,0,1,0,2,0,1,2,1,0' }
        7 { $valid.Surface52[$k][10]='0'; $valid.DeviceRows53[$k][14]='0' }
        8 { $measure='2,2,0,0,0,0,1,1,1,1,0,0,0,0,1,0,0,0,0,0' }
        11 { $prior.Repeat=$near }
        12 { $valid.Device[$k][9]='Conflict' }
        13 { $measure='2,2,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0' }
        15 { $measure=$approx }
        16 { $measure=$approx }
    }
    $base=$miss.Split(',')[0..13] -join ','
    foreach ($name in 'Packed','Affine') { $layers+="$id,4,$name,$base,0" }
    if ($i -eq 9) { continue }
    foreach ($name in $prior.Keys) { $controls+="$id,4,$name,$($prior[$name])" }
    if ($i -ne 10) { $rows+="$id,4,$measure" }
}
$layers | Set-Content -LiteralPath "$out\patrick-layers54.txt" -Encoding ASCII
$controls | Set-Content -LiteralPath "$out\patrick-control55.txt" -Encoding ASCII
& "$PSScriptRoot\Layers54.ps1" -Output $out -Validated51 $valid
& "$PSScriptRoot\Control55.ps1" -Output $out -Validated51 $valid
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid -WarningAction SilentlyContinue
$g=Import-Csv -LiteralPath $summary
if ($g.Models -ne '4' -or $g.CoveredCrops -ne '15' -or $g.EmptyCrops -ne '1' -or
    $g.MissingControls -ne '1' -or $g.MissingRows -ne '1' -or $g.RepeatFailed -ne '1' -or
    $g.OverflowCrops -ne '1' -or $g.Overflow -ne '1' -or $g.Admitted -ne '11' -or $g.Fragments -ne '30' -or
    $g.StaticMisses -ne '2' -or $g.Conflicts -ne '1' -or $g.CoverageMisses -ne '1' -or
    $g.FaceMisses -ne '1' -or $g.OrderMisses -ne '1' -or $g.DepthMisses -ne '1' -or
    $g.GeometryMisses -ne '5' -or $g.FullGeometry -ne '6' -or $g.ExactGeometry -ne '3' -or
    $g.CenterFull -ne '5' -or $g.CenterMisses -ne '6' -or $g.CenterExact -ne '2' -or
    $g.RepeatedModels -ne '2' -or $g.RepeatedExactModels -ne '1' -or $g.RepeatedCenterModels -ne '2' -or
    $g.RepeatedCenterExactModels -ne '1' -or $g.Skipped -ne '0' -or $g.SavedMs -or
    $g.AuthorizesReplay -ne 'False' -or $g.VerifiedRoad -ne 'False') { throw "Unexpected depth totals $g" }
$byId=@{}
foreach ($m in (Import-Csv -LiteralPath $models)) { $byId[$m.Model]=$m }
if ($byId['12'].RepeatedCenterExact -ne 'True' -or $byId['13'].RepeatedFull -ne 'False' -or
    $byId['13'].FullEpochs -ne '1' -or $byId['13'].CenterMisses -ne '1' -or
    $byId['15'].RepeatedCenter -ne 'True' -or $byId['15'].RepeatedExact -ne 'False' -or
    $byId['15'].CenterEpochs -ne '2' -or $byId['15'].ExactEpochs -ne '0') { throw 'Depth epoch qualification failed' }
function Assert-RejectedDepth60 {
    & $check -Output $out -Validated51 $valid -WarningAction SilentlyContinue
    if ((Test-Path -LiteralPath $summary) -or (Test-Path -LiteralPath $models)) { throw 'Invalid depth evidence accepted' }
}
# Duplicate, stale model, bad populations, invalid center, exact layers with
# a changed ordering or depth, and a claimed skip must all fail closed.
foreach ($bad in $rows[2],($rows[1].Replace(',12,4,',',13,4,')),($rows[1].Replace($exact,'2,3,0,0,0,0,0,3,3,1,1,0,0,0,3,0,0,2,2,0')),
    ($rows[1].Replace($exact,'2,2,0,0,0,0,0,3,3,1,1,0,0,0,2,0,0,2,2,0')),
    ($rows[1].Replace($exact,'2,2,0,0,0,0,0,3,3,1,1,0,0,0,3,0,0,2,3,0')),
    ($rows[1].Replace($exact,'2,2,0,0,0,0,0,3,3,1,1,0,0,1,3,0,0,2,2,0')),
    ($rows[1].Replace($exact,'2,2,0,0,0,1,0,3,3,1,1,0,0,0,3,0,0,2,2,0')),
    ($rows[1] -replace ',0$',',1')) {
    $copy=$rows.Clone(); $copy[1]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedDepth60
}
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedDepth60
[IO.File]::Delete($raw)
Assert-RejectedDepth60
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
$valid.Mode='Clean'
Assert-RejectedDepth60
Write-Host 'Verified position-only depth, repeat controls, ordering, probe alignment and cross-epoch evidence.'
