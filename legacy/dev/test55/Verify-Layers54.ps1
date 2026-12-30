param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test55 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'native layers 54'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Layers54.ps1'
$raw=Join-Path $out 'patrick-layers54.txt'
$summary=Join-Path $out 'test55-layers.csv'
$byModel=Join-Path $out 'test55-layers-models.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};DeviceRows53=@{}
    Receipts52=@{};Surface52=@{};Raster52=@{}}
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,Skipped')
$good='1,2,2,0,0,0,0,0,1,3,3,2,10,1,0'
$absent='0,0,0,0,0,0,0,0,0,0,0,0,0,0,0'
$numbers=0,12,12,13,13,14,14,15,16,17,18,12,19
foreach ($i in 1..12) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 11) { $start+180000 } else { $start+$i-1 }
    $id="$tick,$i,$k,f5267481806849cf,61d47169dce53a3b,64,9,$($numbers[$i])"
    $gpu='1,0,1,12,4,3,0,1,1,0,0'; $fields='1,7,7,0,Front,3,1,1,0'
    $coverage='2,2,0,0,0,0,1,0'
    $packed=$good; $affine=$good
    switch ($i) {
        2 {
            # The packed vertex projection fails, but the native crop passes.
            $gpu='0,0,1,12,4,0,0,0,0,0,0'; $fields='1,7,7,0,Fail,0,0,1,0'
        }
        3 { $packed='1,2,2,0,0,1,0,0,0,1,1,1,0,1,0' } # orientation at one pixel
        4 { $packed='1,2,2,0,0,0,1,0,1,3,3,3,0,0,0' } # hidden depth error
        5 { $affine='1,2,2,0,0,0,0,0,1,3,2,2,11,1,0' } # probe alone passes
        6 { $affine=$absent }
        7 {
            # Overflow can belong to a lost pixel, leaving one matched pixel.
            $coverage='2,1,1,0,0,0,1,0'
            $packed='1,2,1,1,0,0,0,1,1,2,2,2,0,1,0'; $affine=$packed
        }
        8 { $gpu='1,0,0,12,4,3,0,1,0,0,0'; $fields='0,7,7,0,Front,3,1,1,0' }
        10 { $coverage='0,0,0,0,0,0,0,0' }
        11 { $affine=$absent }
        12 {
            $coverage='0,1,0,1,0,0,0,0'
            $packed='1,0,1,0,1,0,0,0,0,0,0,0,0,0,0'; $affine='1,0,0,0,0,0,0,0,0,0,0,0,0,0,0'
        }
    }
    $valid.Device[$k]="$id,Prior,Scored,4,1,1,1,896,1".Split(',')
    $valid.DeviceRows53[$k]="$id,Scored,4,1,1,$gpu".Split(',')
    $valid.Receipts52[$k]=$valid.DeviceRows53[$k]
    $valid.Surface52[$k]="$id,4,1,$fields".Split(',')
    $valid.Raster52[$k]=@{Overview="$id,4,Overview,3,3,0,0,0,0,0,0".Split(',')
        NativeCrop="$id,4,NativeCrop,$coverage".Split(',')}
    if ($i -in 9,10) { continue } # Missing both rows vs no layer work due.
    $rows+="$id,4,Packed,$packed"
    $rows+="$id,4,Affine,$affine"
}
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
if ($valid.Counts54 -isnot [scriptblock] -or $valid.Layers54.Count -ne 10 -or
    $valid.Layers54['0000000000000001'].Packed[9] -cne 'Packed' -or
    $valid.Layers54['0000000000000001'].Affine[9] -cne 'Affine') { throw 'Missing verified layer pairs for control comparison' }
$results=@(Import-Csv -LiteralPath $summary)
$p=$results | Where-Object Method -eq 'Packed'
$a=$results | Where-Object Method -eq 'Affine'
if ($results.Count -ne 2 -or $p.Scored -ne '11' -or $p.EmptyCrops -ne '1' -or $p.CoveredCrops -ne '10' -or
    $p.MissingLayers -ne '1' -or $p.Nonempty -ne '9' -or $p.Misses -ne '5' -or $p.FullMatches -ne '4' -or
    $p.WithVertexCheck -ne '3' -or $p.RepeatFullModels -ne '2' -or $p.StaticMisses -ne '1' -or
    $p.TopologyMisses -ne '3' -or $p.DepthMisses -ne '1' -or $p.OverflowCrops -ne '1' -or
    $p.Contradictions -ne '5' -or $p.Fragments -ne '21' -or $p.Multilayer -ne '7' -or
    $a.Unavailable -ne '1' -or $a.PackedPassUnavailable -ne '1' -or $a.EmptyVariants -ne '1' -or
    $a.FullMatches -ne '4' -or $a.MultilayerMatches -ne '4' -or $a.AtProbe -ne '4' -or $a.CenterMatches -ne '7' -or
    $a.WithVertexCheck -ne '3' -or $a.FieldMisses -ne '1' -or $a.Misses -ne '3' -or $a.MaxPpm -ne '11' -or
    $a.Gained -ne '2' -or $a.Lost -ne '1' -or $a.GainedAtProbe -ne '2' -or $a.LostAtProbe -ne '1' -or
    $a.RepeatFullModels -ne '2' -or $a.RepeatProbeModels -ne '2' -or
    $a.Skipped -ne '0' -or $a.AuthorizesReplay -ne 'False' -or $a.SavedMs) { throw "Incorrect layer report $p $a" }
$models=Import-Csv -LiteralPath $byModel
$clean=$models | Where-Object { $_.Method -eq 'Affine' -and $_.Model -eq '13' }
if ($clean.FullEpochs -ne '2' -or $clean.RepeatedAtProbe -ne 'True' -or $clean.Gained -ne '2' -or
    $clean.Multilayer -ne '2' -or $clean.Fragments -ne '6' -or $clean.Near -ne '6' -or $clean.Exact -ne '4' -or
    $clean.MaxPpm -ne '10') { throw 'Missing model-specific layer evidence' }

# Missing work blocks repeatability even after two successful epochs.
$k='0000000000000009'
$receipts=@($valid.Device[$k],$valid.DeviceRows53[$k],$valid.Surface52[$k],
    $valid.Raster52[$k].Overview,$valid.Raster52[$k].NativeCrop)
foreach ($receipt in $receipts) { $receipt[7]='13' }
& $check -Output $out -Validated51 $valid
$clean=Import-Csv -LiteralPath $byModel | Where-Object { $_.Method -eq 'Affine' -and $_.Model -eq '13' }
if ($clean.FullEpochs -ne '2' -or $clean.MissingLayers -ne '1' -or $clean.RepeatedFull -ne 'False') {
    throw 'Ignored a missing comparison'
}
foreach ($receipt in $receipts) { $receipt[7]='17' }

# Two full matches in one epoch still count as one observation in time.
$k='0000000000000002'
$receipts=@($valid.Device[$k],$valid.DeviceRows53[$k],$valid.Surface52[$k],
    $valid.Raster52[$k].Overview,$valid.Raster52[$k].NativeCrop)
foreach ($receipt in $receipts) { $receipt[1]='1' }
$copy=$rows.Clone()
foreach ($j in 3,4) { $copy[$j]=$copy[$j] -replace ",2,$k,",",1,$k," }
$copy | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
$clean=Import-Csv -LiteralPath $byModel | Where-Object { $_.Method -eq 'Packed' -and $_.Model -eq '12' }
if ($clean.FullMatches -ne '2' -or $clean.FullEpochs -ne '1' -or $clean.RepeatedFull -ne 'False') {
    throw 'Duplicate epoch repeated'
}
foreach ($receipt in $receipts) { $receipt[1]='2' }

function Assert-RejectedLayers54 {
    & $check -Output $out -Validated51 $valid
    if ($valid.ContainsKey('Layers54') -or $valid.ContainsKey('Counts54')) { throw 'Control comparison retained rejected layer data' }
    if ((Test-Path -LiteralPath $summary) -or (Test-Path -LiteralPath $byModel)) { throw 'Invalid layer comparison accepted' }
}
# Reject wrong identities, mismatched coverage, incomplete and duplicate
# methods, unavailable Packed, impossible layer counts and skipped draws.
$prefix=$rows[1].Substring(0,$rows[1].Length-$good.Length)
foreach ($bad in $rows[2],($rows[1] -replace ',12,4,Packed,',',21,4,Packed,'),($prefix+$absent),
    ($prefix+'1,2,1,1,0,0,0,0,0,1,1,1,0,1,0'),($prefix+'1,2,2,0,0,0,0,3,0,0,0,0,0,0,0'),
    ($prefix+'1,2,2,0,0,0,0,0,1,2,2,2,0,1,0'),($prefix+'1,2,2,0,0,0,0,0,1,6,6,6,0,1,0'),
    ($prefix+'1,2,2,0,0,0,0,0,1,3,2,3,11,1,0'),($prefix+'1,2,2,0,0,0,0,0,1,3,2,2,10,1,0'),
    ($prefix+'1,2,2,0,0,0,0,0,1,3,3,2,11,1,0'),($prefix+'1,2,2,0,0,1,1,0,0,1,1,1,0,1,0'),
    ($prefix+'1,2,2,0,0,0,0,0,2,4,1,1,11,1,0'),($rows[1] -replace ',0$',',1')) {
    $copy=$rows.Clone(); $copy[1]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedLayers54
}
foreach ($bad in ($rows[2] -replace ',Affine,1,',',Affine,0,'),($rows[2] -replace ',1,2,2,',',1,3,3,')) {
    $copy=$rows.Clone(); $copy[2]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    Assert-RejectedLayers54
}
$rows[0..19] | Set-Content -LiteralPath $raw -Encoding ASCII
Assert-RejectedLayers54
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedLayers54
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
$valid.Mode='Clean'
Assert-RejectedLayers54
Write-Host 'Verified per-layer native coverage, probe and model comparisons, missing observations and rejection of inconsistent reports.'
