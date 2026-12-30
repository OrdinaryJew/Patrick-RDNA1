# Each trial contains one prior-model baseline, an independent replay of
# the reference, two input substitutions, and one generated alternative.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
if ($null -ne $Validated51) { [void]$Validated51.Remove('Trials55') }
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test57-control.csv'
$byModel=Join-Path $Output 'test57-control-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic' -or !$Validated51.Windows.Count -or
    !$Validated51.DeviceRows53.Count -or !$Validated51.ContainsKey('Layers54') -or
    $Validated51.Counts54 -isnot [scriptblock]) { return }
$counts=$Validated51.Counts54
$methods='Packed','Repeat','LivePosition','LiveFields','Analytic'
$raw=Join-Path $Output 'patrick-control55.txt'
Assert-PlainPath $raw
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,NearX,NearY,NearW,Opposite,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){3}(?:Packed|Repeat|LivePosition|LiveFields|Analytic),1,(?:(?:0|[1-9][0-9]{0,4}),){8}'+
    '(?:(?:0|[1-9][0-9]{0,5}),){3}(?:0|[1-9][0-9]{0,7}),[01],(?:(?:0|[1-9][0-9]{0,5}),){4}0\z'
$trials=@{}
if ([IO.File]::Exists($raw)) {
    $reader=[IO.File]::OpenText($raw)
    try {
        if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 2MB) { return }
        [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($reader.BaseStream.ReadByte() -ne 10) { return }
        [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return }
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($line.Length -gt 256 -or $line -cnotmatch $pattern) { return }
            $f=$line.Split(','); $k=$f[2]; $method=$f[9]
            # Layers54 has already checked each identity against the device,
            # stream, surface, both raster views and retired GPU receipt.
            $packed=$Validated51.Layers54[$k].Packed
            $crop=$Validated51.Raster52[$k].NativeCrop
            if (!$packed -or !$crop -or !(& $counts $f $crop)) { return }
            $last=if ($method -ceq 'Packed') { 23 } else { 8 }
            for ($j=0;$j -le $last;$j++) { if ($f[$j] -cne $packed[$j]) { return } }
            # Near is the intersection of the three per-axis sets.
            $n=[int]$f[19]; $near=[int]$f[20]; $sum=0
            foreach ($j in 24..26) {
                $axis=[int]$f[$j]
                if ($axis -lt $near -or $axis -gt $n) { return }
                $sum+=$axis
            }
            $opposite=[int]$f[27]; $multi=[int]$f[18]
            $common=[int]$f[11]-[int]$f[13]-[int]$f[15]
            $limit=[math]::Min(8,[int]$f[8])
            if ($sum-2*$n -gt $near -or $opposite -gt $multi -or
                $n -gt $common+$opposite+($limit-1)*($multi-$opposite)) { return }
            if (!$trials.ContainsKey($k)) { $trials[$k]=@{} }
            if ($trials[$k].ContainsKey($method)) { return }
            $trials[$k][$method]=$f
        }
    } finally { $reader.Dispose() }
}
# An interrupted set cannot contribute any evidence. A completely absent
# set can still be counted against the expected population of covered crops.
foreach ($trial in $trials.Values) { if ($trial.Count -ne $methods.Count) { return } }

$counters=@('Unscored','Moving','MissingPairs','EmptyCrops','CoveredCrops','MissingLayers','MissingControls',
    'EmptyReference','RepeatFailed','Admitted','StaticMisses','ReferencePixels','Multilayer','Opposite',
    'MatchedGeometry','ComparableFragments','PackedFieldMisses','OnlyPositionRestored','OnlyFieldsRestored',
    'EitherRestored','NeitherRestored','AnalyticGained','AnalyticLost','AnalyticFull','AnalyticAtProbe',
    'AnalyticWithVertexCheck','PackedFull','Contradictions')
foreach ($method in $methods) {
    foreach ($suffix in 'GeometryMisses','Fragments','Near','Exact','NearX','NearY','NearW','ComparableNear') {
        $counters+="$method$suffix"
    }
}
function New-PatrickControl55($id,$model) {
    $row=[ordered]@{Segment=$id;Mesh='f5267481806849cf';Pixel='61d47169dce53a3b'}
    if ($model) { $row.Model=$model }
    foreach ($name in $counters) { $row[$name]=0L }
    foreach ($method in $methods) { $row["${method}MaxPpm"]=0 }
    if ($model) {
        $row.FullEpochs=0; $row.RepeatedAnalytic=$false
    } else {
        $row.RepeatedAnalyticModels=0
        $row.Scope='Private crops. Substitutions compare all layers only when every geometry check passes. No visible replacements.'
    }
    $row.AuthorizesReplay=$false; $row.SavedMs=$null
    return [pscustomobject]$row
}
function Test-PatrickGeometry55($f) {
    return ([int]$f[19] -gt 0 -and ($f[13..17] -join '') -ceq '00000')
}
$models=@{}; $epochs=@{}; $groups=@{}
foreach ($d in $Validated51.DeviceRows53.Values) {
    if ($d[3] -cne 'f5267481806849cf' -or $d[4] -cne '61d47169dce53a3b' -or
        $d[5] -cne '64' -or $d[7] -ceq '0') { continue }
    $k=$d[2]; $s=$Validated51.Surface52[$k]; $crop=$Validated51.Raster52[$k].NativeCrop
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$d[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $tag="$id/$($d[7])"
        if (!$models.ContainsKey($tag)) {
            $models[$tag]=New-PatrickControl55 $id $d[7]
            $epochs[$tag]=@{}
        }
        $m=$models[$tag]
        if ($d[8] -cne 'Scored' -or !$s) { $m.Unscored++; continue }
        if ($s[9] -cne '1') { continue }
        $m.Moving++
        if ($s[17] -cne '1' -or !$crop) { $m.MissingPairs++; continue }
        if ([int]$crop[10]+[int]$crop[11] -eq 0) { $m.EmptyCrops++; continue }
        $m.CoveredCrops++
        if (!$Validated51.Layers54[$k]) { $m.MissingLayers++; continue }
        $trial=$trials[$k]
        if (!$trial) { $m.MissingControls++; continue }
        $repeat=$trial.Repeat
        if ($repeat[11] -ceq '0') { $m.EmptyReference++; continue }
        if (!(Test-PatrickGeometry55 $repeat) -or $repeat[19] -cne $repeat[21]) { $m.RepeatFailed++; continue }
        $m.Admitted++
        $m.ReferencePixels+=[long]$repeat[11]; $m.Multilayer+=[long]$repeat[18]; $m.Opposite+=[long]$repeat[27]
        $fixed=($s[10] -ceq '1' -and $Validated51.Device[$k][9] -cnotin 'Conflict','Invalid')
        if (!$fixed) { $m.StaticMisses++ }
        $passes=@{}; $comparable=$true
        foreach ($method in $methods) {
            $f=$trial[$method]
            $geometry=Test-PatrickGeometry55 $f
            if ($geometry -and ($f[18] -cne $repeat[18] -or $f[19] -cne $repeat[19] -or $f[27] -cne $repeat[27])) { return }
            $comparable=$comparable -and $geometry
            $passes[$method]=($geometry -and $f[19] -ceq $f[20])
            $m."${method}GeometryMisses"+=[int](!$geometry)
            $m."${method}Fragments"+=[long]$f[19]
            $m."${method}Near"+=[long]$f[20]; $m."${method}Exact"+=[long]$f[21]
            $m."${method}NearX"+=[long]$f[24]; $m."${method}NearY"+=[long]$f[25]; $m."${method}NearW"+=[long]$f[26]
            $m."${method}MaxPpm"=[math]::Max($m."${method}MaxPpm",[int]$f[22])
        }
        if ($fixed -and $passes.Packed) { $m.PackedFull++ }
        if ($fixed -and $passes.Analytic) {
            $m.AnalyticFull++; $epochs[$tag][$d[1]]=$true
            $m.AnalyticAtProbe+=[int]$trial.Analytic[23]
            $m.AnalyticWithVertexCheck+=[int]($s[12] -ceq '7' -and $s[14] -cne 'Fail')
            if (!$passes.Packed) { $m.AnalyticGained++ }
        } else {
            $m.Contradictions++
            if ($fixed -and $passes.Packed) { $m.AnalyticLost++ }
        }
        if (!$comparable) { continue }
        $m.MatchedGeometry++; $m.ComparableFragments+=[long]$repeat[19]
        foreach ($method in $methods) { $m."${method}ComparableNear"+=[long]$trial[$method][20] }
        if (!$passes.Packed) {
            $m.PackedFieldMisses++
            if ($passes.LivePosition -and $passes.LiveFields) { $m.EitherRestored++ }
            elseif ($passes.LivePosition) { $m.OnlyPositionRestored++ }
            elseif ($passes.LiveFields) { $m.OnlyFieldsRestored++ }
            else { $m.NeitherRestored++ }
        }
    }
}
if (!$models.Count) { return }
$Validated51.Trials55=$trials
foreach ($tag in $models.Keys) {
    $m=$models[$tag]; $id=$m.Segment
    $m.FullEpochs=$epochs[$tag].Count
    $m.RepeatedAnalytic=($m.FullEpochs -ge 2 -and !$m.Unscored -and !$m.MissingPairs -and $m.AnalyticFull -eq $m.CoveredCrops)
    if (!$groups.ContainsKey($id)) { $groups[$id]=New-PatrickControl55 $id $null }
    $g=$groups[$id]
    foreach ($name in $counters) { $g.$name+=$m.$name }
    foreach ($method in $methods) {
        $g."${method}MaxPpm"=[math]::Max($g."${method}MaxPpm",$m."${method}MaxPpm")
    }
    $g.RepeatedAnalyticModels+=[int]$m.RepeatedAnalytic
}
$models.Values | Sort-Object Segment,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment)) {
    Write-Host "  $($g.Segment) private controls    Exact repeat $($g.Admitted)/$($g.CoveredCrops)    Analytic full $($g.AnalyticFull)    At probe $($g.AnalyticAtProbe)"
    Write-Host "    Matched geometry    Near fragments of $($g.ComparableFragments)    Packed $($g.PackedComparableNear)    Live position $($g.LivePositionComparableNear)    Live fields $($g.LiveFieldsComparableNear)    Analytic $($g.AnalyticComparableNear)"
}
