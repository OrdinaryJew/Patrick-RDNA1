param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'scene 61'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Scene61.ps1'
$raw=Join-Path $out 'patrick-scene61.txt'
$depthFile=Join-Path $out 'patrick-depth60.txt'
$summary=Join-Path $out 'test61-scene.csv'
$models=Join-Path $out 'test61-scene-models.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};DeviceRows53=@{}
    Surface52=@{};Raster52=@{};Trials55=@{}}
$depth=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Fragments,ExactDepth,Single,Equal,Close,Separated,OrderMismatch,ZAligned,Other,Unknown,CenterLayers,CenterAligned,Skipped')
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Model,Pass,Route,PassedSamples,DrawTicks,Frequency,Skipped')
$routes='Compact','Extended','Direct','Indexed','Indirect','Ordered'
$max='18446744073709551615'
foreach ($i in 1..16) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 16) { $start+180000 } else { $start+$i-1 }
    $model=if ($i -le 2 -or $i -eq 16) { 12 } elseif ($i -le 4) { 13 } elseif ($i -le 6) { 14 }
        elseif ($i -le 8) { 15 } elseif ($i -le 13) { 16 } elseif ($i -eq 14) { 17 } else { 18 }
    $epoch=if ($i -eq 4) { 3 } else { $i }
    $pass=if ($i -eq 2) { '0000000000000001' } else { $k }
    $prefix="$tick,$epoch,$k,f5267481806849cf,61d47169dce53a3b"
    $samples=if ($i -eq 1) { $max } elseif ($i -eq 6) { 0 } else { 5 }
    $route=$routes[($i-1)%6]
    if ($i -ne 8) { $rows+="$prefix,$model,$pass,$route,$samples,9,1000,0" }
    if ($i -eq 14) { continue } # query retired without a device receipt
    $id="$prefix,64,9,$model"
    $valid.Device[$k]="$id,Prior,Scored,4,1,1,1,896,1".Split(',')
    $valid.DeviceRows53[$k]="$id,Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0".Split(',')
    if ($i -eq 15) { $valid.DeviceRows53[$k][8]='NotRun'; continue }
    $valid.Surface52[$k]="$id,4,1,1,7,7,0,Front,3,1,1,0".Split(',')
    $valid.Raster52[$k]=@{NativeCrop="$id,4,NativeCrop,2,2,0,0,0,0,1,0".Split(',')}
    $repeat='1,2,2,0,0,0,0,0,1,3,3,3,0,1,3,3,3,1,0'
    $measure='2,2,0,0,0,0,0,3,3,1,1,0,0,0,3,0,0,2,2,0'
    switch ($i) {
        3 { $measure='2,2,0,0,0,0,0,3,2,1,0,1,0,0,3,0,0,2,2,0' }
        4 { $measure='2,2,0,0,0,0,0,3,3,1,0,0,1,0,2,1,0,2,1,0' }
        9 { $repeat='1,2,2,0,0,0,0,0,1,3,3,2,10,1,3,3,3,1,0' }
        10 { $measure='2,2,0,0,0,0,1,1,1,1,0,0,0,0,1,0,0,0,0,0' }
        11 { $measure='2,2,0,0,0,1,0,3,1,1,0,0,1,0,2,0,1,2,1,0' }
    }
    $valid.Trials55[$k]=@{Repeat="$id,4,Repeat,$repeat".Split(',');Packed="$id,4,Packed,$repeat".Split(',')}
    $depth+="$id,4,$measure"
}
$depth | Set-Content -LiteralPath $depthFile -Encoding ASCII
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& "$PSScriptRoot\Depth60.ps1" -Output $out -Validated51 $valid -WarningAction SilentlyContinue
& $check -Output $out -Validated51 $valid
$g=Import-Csv -LiteralPath $summary
if ($g.Models -ne '6' -or $g.Devices -ne '14' -or $g.Unmatched -ne '1' -or $g.Unscored -ne '1' -or
    $g.OriginalPassing -ne '12' -or $g.OriginalZero -ne '1' -or $g.Missing -ne '1' -or
    $g.OriginalPassingEpochs -ne '11' -or $g.OriginalPassingPasses -ne '11' -or
    $g.Admitted -ne '11' -or $g.AdmittedMissing -ne '1' -or $g.AdmittedZero -ne '1' -or
    $g.PassingAdmitted -ne '9' -or $g.PassingFull -ne '8' -or $g.PassingExact -ne '7' -or
    $g.PassingCenter -ne '7' -or $g.PassingCenterExact -ne '6' -or
    $g.RepeatedModels -ne '1' -or $g.RepeatedCenterExactModels -ne '1' -or
    $g.Skipped -ne '0' -or $g.SavedMs -or $g.AuthorizesReplay -ne 'False' -or
    $g.VerifiedRoad -ne 'False' -or $g.VerifiedGuardrail -ne 'False') { throw "Unexpected scene totals $g" }
foreach ($route in $routes) { if (![int]$g.$route) { throw "Missing $route draw" } }
$byId=@{}
foreach ($m in (Import-Csv -LiteralPath $models)) { $byId[$m.Model]=$m }
if ($byId['12'].RepeatedCenterExact -ne 'True' -or $byId['12'].PassingFullPasses -ne '1' -or
    $byId['12'].PassingCenterExactSamples -ne '18446744073709551620' -or
    $byId['13'].PassingFullEpochs -ne '1' -or $byId['13'].RepeatedFull -ne 'False' -or
    $byId['14'].RepeatedFull -ne 'False' -or $byId['15'].RepeatedFull -ne 'False' -or
    $byId['16'].PassingFullEpochs -ne '2' -or $byId['16'].RepeatedFull -ne 'False' -or
    $byId['17'].Unmatched -ne '1' -or $byId['17'].OriginalPassing -ne '0') { throw 'Scene qualification failed' }
function Assert-RejectedScene61 {
    & $check -Output $out -Validated51 $valid -WarningAction SilentlyContinue
    if ((Test-Path -LiteralPath $summary) -or (Test-Path -LiteralPath $models)) { throw 'Invalid scene evidence accepted' }
}
foreach ($bad in $rows[2],($rows[1].Replace("$start,1,","$start,2,")),($rows[1].Replace("$start,","$($start+1),")),
    ($rows[1].Replace(',12,',',13,')),($rows[1].Replace('f526','F526')),($rows[1].Replace('61d4','61d5')),
    ($rows[1].Replace('0000000000000001,f526','0000000000000000,f526')),($rows[1].Replace(',12,',',0,')),
    ($rows[1].Replace(',0000000000000001,Compact',',000000000000000A,Compact')),
    ($rows[1].Replace('Compact','compact')),($rows[1].Replace($max,'18446744073709551616')),
    ($rows[1].Replace(',9,1000,',',-1,1000,')),($rows[1].Replace(',9,1000,',',9,18446744073709551616,')),
    ($rows[1] -replace ',0$',',1')) {
    $copy=$rows.Clone(); $copy[1]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedScene61
}
$copy=$rows.Clone(); $copy[0]=$copy[0].Replace('Pass,','pass,')
$copy | Set-Content -LiteralPath $raw -Encoding ASCII
Assert-RejectedScene61
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedScene61
$tooMany=@($rows[0]; foreach ($n in 100..6244) {
    "$start,1,$($n.ToString('x16')),f5267481806849cf,61d47169dce53a3b,1,0000000000000000,Compact,0,0,0,0"
})
$tooMany | Set-Content -LiteralPath $raw -Encoding ASCII
Assert-RejectedScene61
[IO.File]::Delete($raw)
Assert-RejectedScene61
# A rejected rerun of depth can no longer contribute any admissions.
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
[IO.File]::Delete($depthFile)
& "$PSScriptRoot\Depth60.ps1" -Output $out -Validated51 $valid -WarningAction SilentlyContinue
& $check -Output $out -Validated51 $valid
$g=Import-Csv -LiteralPath $summary
if ($g.OriginalPassing -ne '12' -or $g.Admitted -ne '0' -or $g.RepeatedModels -ne '0') { throw 'Stale depth reuse' }
$valid.Mode='Clean'
Assert-RejectedScene61
Write-Host 'Verified whole-draw scene evidence, exact input joins, depth exclusions and repeated model checks.'
