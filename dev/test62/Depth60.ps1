# The position-only draw has its own shader. Packed identifies the input,
# while the exact Repeat of the live reference establishes the control.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
if ($null -ne $Validated51) {
    [void]$Validated51.Remove('Depth60')
    [void]$Validated51.Remove('DepthModels60')
}
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-depth.csv'
$byModel=Join-Path $Output 'test62-depth-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic') { return }
if (!$Validated51.Windows.Count -or !$Validated51.DeviceRows53.Count -or !$Validated51.Surface52.Count -or
    !$Validated51.Raster52.Count -or !$Validated51.ContainsKey('Trials55')) {
    Write-Warning 'Depth comparison requires validated device, surface and control reports.'
    return
}
$raw=Join-Path $Output 'patrick-depth60.txt'
Assert-PlainPath $raw
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Fragments,ExactDepth,Single,Equal,Close,Separated,OrderMismatch,ZAligned,Other,Unknown,CenterLayers,CenterAligned,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){3}(?:(?:0|[1-9][0-9]{0,5}),){19}0\z'
function Test-DepthControl60($r) {
    return ($r -and $r[11] -cne '0' -and ($r[13..17] -join '') -ceq '00000' -and
        $r[19] -cne '0' -and $r[19] -ceq $r[21])
}
function Test-DepthCounts60($f,$r) {
    $refPixels=[int]$f[9]; $lost=[int]$f[11]; $added=[int]$f[12]
    $common=$refPixels-$lost; $face=[int]$f[13]; $overflow=[int]$f[15]
    $fragments=[int]$f[16]; $exact=[int]$f[17]
    $single=[int]$f[18]; $multi=[int]$f[19]+[int]$f[20]+[int]$f[21]
    $classified=$single+$multi; $order=[int]$f[22]; $aligned=[int]$f[23]
    $center=[int]$f[26]; $centerZ=[int]$f[27]; $limit=[math]::Min(8,[int]$f[8])
    # Overflow can occur in common pixels and also on either side alone.
    $hidden=$common-$face-$classified
    if ($refPixels+$added -gt 57600 -or $common -ne [int]$f[10]-$added -or
        $hidden -lt 0 -or $hidden -gt $overflow -or $overflow-$hidden -gt $lost+$added -or
        $fragments -lt $single+2*$multi -or $fragments -gt $single+$limit*$multi -or
        $exact -gt $fragments -or [int]$f[14] -gt $classified -or [int]$f[14] -gt $fragments-$exact -or
        $order -gt $multi -or $order -gt $fragments-$exact -or
        $aligned+[int]$f[24]+[int]$f[25] -ne $fragments -or
        $center -gt $limit -or $centerZ -gt $center -or $centerZ -gt $aligned -or
        $center-$centerZ -gt $fragments-$aligned -or ($center -eq 1 -and !$single)) { return $false }
    if ($center -gt 1 -and (!$multi -or $fragments-$center -lt $single+2*($multi-1) -or
        $fragments-$center -gt $single+$limit*($multi-1))) { return $false }
    if (!$overflow -and (Test-DepthControl60 $r)) {
        # The matched part must be a subset of the layers in Repeat. The
        # unclassified reference pixels must account for all other layers.
        $restMulti=[int]$r[18]-$multi
        $restSingle=$refPixels-$classified-$restMulti
        $restFragments=[int]$r[19]-$fragments
        if ($restMulti -lt 0 -or $restSingle -lt 0 -or $restFragments -lt $restSingle+2*$restMulti -or
            $restFragments -gt $restSingle+$limit*$restMulti -or ($center -and $r[23] -cne '1') -or
            ($classified -eq $refPixels -and [bool]$center -ne ($r[23] -ceq '1'))) { return $false }
    }
    return $true
}
function Read-Depth60 {
    if (![IO.File]::Exists($raw)) { return }
    $reader=[IO.File]::OpenText($raw)
    $set=@{}
    try {
        if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 1MB) { return }
        [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($reader.BaseStream.ReadByte() -ne 10) { return }
        [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return }
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($line.Length -gt 256 -or $line -cnotmatch $pattern -or $set.Count -ge 1280) { return }
            $f=$line.Split(','); $k=$f[2]
            $control=$Validated51.Trials55[$k]
            if (!$control.Packed -or !$control.Repeat -or $set.ContainsKey($k)) { return }
            # Control55 already checked the first nine fields against the
            # original GPU receipt, both raster views and the surface row.
            for ($j=0;$j -le 8;$j++) {
                if ($f[$j] -cne $control.Packed[$j] -or $f[$j] -cne $control.Repeat[$j]) { return }
            }
            if ($f[9] -cne $control.Repeat[11] -or !(Test-DepthCounts60 $f $control.Repeat)) { return }
            $set[$k]=$f
        }
    } finally { $reader.Dispose() }
    return $set
}
$rows=Read-Depth60
if (!$rows.Count) {
    Write-Warning 'Depth comparison omitted. The log is missing, empty, invalid or inconsistent with its controls.'
    return
}

$measures=$header.Split(',')[9..27]
$counters=@('Unscored','Conflicts','Moving','MissingPairs','EmptyCrops','CoveredCrops','MissingControls',
    'EmptyReference','RepeatFailed','MissingRows','OverflowCrops','Admitted','StaticMisses','CoverageMisses',
    'FaceMisses','DepthMisses','OrderMisses','GeometryMisses','FullGeometry','ExactGeometry','CenterCrops',
    'CenterMisses','CenterFull','CenterExact')+$measures
function New-DepthTotals60($id,$model) {
    $row=[ordered]@{Segment=$id;Mesh='f5267481806849cf';Pixel='61d47169dce53a3b';Stride=64}
    if ($model) { $row.Model=$model }
    foreach ($name in $counters) { $row[$name]=0L }
    $row.FullEpochs=0; $row.ExactEpochs=0; $row.CenterEpochs=0; $row.CenterExactEpochs=0
    if ($model) {
        $row.RepeatedFull=$false; $row.RepeatedExact=$false
        $row.RepeatedCenter=$false; $row.RepeatedCenterExact=$false
    } else {
        $row.Models=0; $row.RepeatedModels=0; $row.RepeatedExactModels=0
        $row.RepeatedCenterModels=0; $row.RepeatedCenterExactModels=0
    }
    $row.Scope='Private position-only crops from the 1080p reference grid before occlusion. CenterFull requires every probe layer to be Z-aligned. Fields, materials and road identity are unverified.'
    $row.Skipped=0; $row.SavedMs=$null; $row.AuthorizesReplay=$false; $row.VerifiedRoad=$false
    return [pscustomobject]$row
}
$models=@{}; $groups=@{}; $epochs=@{}; $admissions=@{}
foreach ($d in $Validated51.DeviceRows53.Values) {
    if ($d[3] -cne 'f5267481806849cf' -or $d[4] -cne '61d47169dce53a3b' -or
        $d[5] -cne '64' -or $d[7] -ceq '0') { continue }
    $k=$d[2]; $s=$Validated51.Surface52[$k]; $stream=$Validated51.Device[$k]
    $crop=$Validated51.Raster52[$k].NativeCrop; $repeat=$Validated51.Trials55[$k].Repeat
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$d[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $tag="$id/$($d[7])"
        if (!$models.ContainsKey($tag)) {
            $models[$tag]=New-DepthTotals60 $id $d[7]
            $epochs[$tag]=@{Full=@{};Exact=@{};Center=@{};CenterExact=@{}}
        }
        $m=$models[$tag]
        $conflict=(!$stream -or $stream[9] -cin 'Conflict','Invalid' -or $d[8] -cin 'Stale','Indices','Conflict','Invalid')
        if ($conflict) { $m.Conflicts++ }
        if ($d[8] -cne 'Scored' -or !$s) { $m.Unscored++; continue }
        if ($s[9] -cne '1') { continue }
        $m.Moving++
        if ($s[17] -cne '1' -or !$crop) { $m.MissingPairs++; continue }
        if ([int]$crop[10]+[int]$crop[11] -eq 0) { $m.EmptyCrops++; continue }
        $m.CoveredCrops++
        if (!$repeat) { $m.MissingControls++; continue }
        if ($repeat[11] -ceq '0') { $m.EmptyReference++; continue }
        if (!(Test-DepthControl60 $repeat)) { $m.RepeatFailed++; continue }
        $f=$rows[$k]
        if (!$f) { $m.MissingRows++; continue }
        if ($f[15] -cne '0') { $m.OverflowCrops++; $m.Overflow+=[long]$f[15]; continue }
        $m.Admitted++
        for ($j=0;$j -lt $measures.Count;$j++) {
            $name=$measures[$j]
            $m.$name+=[long]$f[$j+9]
        }
        $static=($s[10] -ceq '1' -and !$conflict)
        if (!$static) { $m.StaticMisses++ }
        if ($f[11] -cne '0' -or $f[12] -cne '0') { $m.CoverageMisses++ }
        if ($f[13] -cne '0') { $m.FaceMisses++ }
        if ($f[14] -cne '0') { $m.DepthMisses++ }
        if ($f[22] -cne '0') { $m.OrderMisses++ }
        $match=($static -and $f[16] -cne '0' -and ($f[11..14] -join '') -ceq '0000' -and $f[22] -ceq '0')
        $probe=($repeat[23] -ceq '1')
        if ($probe) { $m.CenterCrops++ }
        $aligned=($probe -and $match -and $f[26] -cne '0' -and $f[26] -ceq $f[27])
        # Publish only after all receipt, crop, repeat and overflow gates.
        # Keep geometry misses in the denominator for the scene comparison.
        $admissions[$k]=@{Full=$match;Exact=($match -and $f[16] -ceq $f[17]);Center=$aligned}
        if ($probe -and !$aligned) { $m.CenterMisses++ }
        if (!$match) { $m.GeometryMisses++; continue }
        $m.FullGeometry++; $epochs[$tag].Full[$d[1]]=$true
        if ($aligned) { $m.CenterFull++; $epochs[$tag].Center[$d[1]]=$true }
        if ($f[16] -ceq $f[17]) {
            $m.ExactGeometry++; $epochs[$tag].Exact[$d[1]]=$true
            if ($aligned) { $m.CenterExact++; $epochs[$tag].CenterExact[$d[1]]=$true }
        }
    }
}
if (!$models.Count) { return }
$rollups='Full','Exact','Center','CenterExact'
foreach ($tag in $models.Keys) {
    $m=$models[$tag]; $id=$m.Segment
    if (!$groups.ContainsKey($id)) {
        $groups[$id]=New-DepthTotals60 $id $null
        $epochs[$id]=@{Full=@{};Exact=@{};Center=@{};CenterExact=@{}}
    }
    $g=$groups[$id]; $g.Models++
    foreach ($name in $counters) { $g.$name+=$m.$name }
    foreach ($kind in $rollups) {
        $m."${kind}Epochs"=$epochs[$tag][$kind].Count
        foreach ($e in $epochs[$tag][$kind].Keys) { $epochs[$id][$kind][$e]=$true }
        $g."${kind}Epochs"=$epochs[$id][$kind].Count
    }
    $complete=(!$m.Unscored -and !$m.Conflicts -and !$m.MissingPairs -and $m.FullGeometry -eq $m.CoveredCrops)
    $m.RepeatedFull=($complete -and $m.FullEpochs -ge 2)
    $m.RepeatedExact=($m.RepeatedFull -and $m.ExactGeometry -eq $m.CoveredCrops)
    $m.RepeatedCenter=($m.RepeatedFull -and !$m.CenterMisses -and $m.CenterEpochs -ge 2)
    $m.RepeatedCenterExact=($m.RepeatedCenter -and $m.RepeatedExact)
    $g.RepeatedModels+=[int]$m.RepeatedFull
    $g.RepeatedExactModels+=[int]$m.RepeatedExact
    $g.RepeatedCenterModels+=[int]$m.RepeatedCenter
    $g.RepeatedCenterExactModels+=[int]$m.RepeatedCenterExact
}
$models.Values | Sort-Object Segment,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment | Export-Csv -LiteralPath $dest -NoTypeInformation
$Validated51.Depth60=$admissions
$Validated51.DepthModels60=$models
foreach ($g in ($groups.Values | Sort-Object Segment)) {
    Write-Host "  $($g.Segment) private depth    Static geometry $($g.FullGeometry)/$($g.CoveredCrops)    Exact $($g.ExactGeometry)    All probe layers aligned $($g.CenterFull)"
    if ($g.MissingControls -or $g.RepeatFailed -or $g.MissingRows -or $g.OverflowCrops -or $g.Conflicts) {
        Write-Warning 'Some depth observations failed validation or were unavailable. Check the exclusion counts in test62-depth.csv.'
    }
}
