# Private native-crop diagnostics. The three live controls depend on the
# retired draw, so they can never count as generated geometry.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test60-perspective.csv'
$byModel=Join-Path $Output 'test60-perspective-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic' -or !$Validated51.Windows.Count -or !$Validated51.DeviceRows53.Count -or
    !$Validated51.ContainsKey('Trials55') -or $Validated51.Counts54 -isnot [scriptblock]) { return }

$newMethods='LiveReciprocal','LiveDirect','LiveSplit','GeneratedDirect','GeneratedSplit','GeneratedW'
$methods=@('Packed','Analytic')+$newMethods
# GeneratedW has no identical live variant. LiveSplit gives it a check
# on explicitly interpolated W but cannot validate reconstructed XY.
$partners=@{Analytic='LiveReciprocal';GeneratedDirect='LiveDirect';GeneratedSplit='LiveSplit'}
$counts=$Validated51.Counts54
$raw=Join-Path $Output 'patrick-perspective56.txt'
Assert-PlainPath $raw
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,NearX,NearY,NearW,Opposite,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){3}(?:'+($newMethods -join '|')+'),1,(?:(?:0|[1-9][0-9]{0,4}),){8}'+
    '(?:(?:0|[1-9][0-9]{0,5}),){3}(?:0|[1-9][0-9]{0,7}),[01],(?:(?:0|[1-9][0-9]{0,5}),){4}0\z'
$sets=@{}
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
            $control=$Validated51.Trials55[$k]; $crop=$Validated51.Raster52[$k].NativeCrop
            if (!$control -or !$crop -or !(& $counts $f $crop)) { return }
            # Control55 has already joined Packed to both views, the
            # surface, stream and GPU completion receipts via Layers54.
            for ($j=0;$j -le 8;$j++) { if ($f[$j] -cne $control.Packed[$j]) { return } }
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
            if (!$sets.ContainsKey($k)) { $sets[$k]=@{Packed=$control.Packed;Analytic=$control.Analytic} }
            if ($sets[$k].ContainsKey($method)) { return }
            $sets[$k][$method]=$f
        }
    } finally { $reader.Dispose() }
}
foreach ($entry in $sets.Values) { if ($entry.Count -ne $methods.Count) { return } }

$counters='Unscored','MissingPairs','EmptyCrops','CoveredCrops','MissingControls','MissingSets','RepeatFailed',
    'Admitted','StaticMisses','GeometryMisses','FieldMisses','Fragments','Near','Exact','NearX','NearY','NearW',
    'ComparableCrops','ComparableFragments','ComparableNear','ComparableNearX','ComparableNearY','ComparableNearW',
    'WinsVsPacked','LossesVsPacked','FieldAndGeometryMatches','PartnerMatches','BothMatch','GeneratedFull',
    'GeneratedAtProbe','WithVertexCheck','FullGained','FullLost'
function New-PatrickPerspective56($id,$method,$model) {
    $row=[ordered]@{Segment=$id;Mesh='f5267481806849cf';Pixel='61d47169dce53a3b';Method=$method
        LiveInput=($method -clike 'Live*');LivePartner=$partners[$method]}
    if ($model) { $row.Model=$model }
    foreach ($name in $counters) { $row[$name]=0L }
    $row.MaxPpm=0
    if ($model) {
        $row.FullEpochs=0; $row.RepeatedFull=$false
    } else {
        $row.RepeatedModels=0
        $row.Scope='Private draws. Comparable columns require identical geometry across all methods. GeneratedFull requires static bytes and every matched layer.'
    }
    $row.Skipped=0; $row.SavedMs=$null; $row.AuthorizesReplay=$false
    return [pscustomobject]$row
}
function Test-PatrickPerspectiveGeometry56($f) {
    return ([int]$f[19] -gt 0 -and ($f[13..17] -join '') -ceq '00000')
}
$models=@{}; $epochs=@{}; $groups=@{}
foreach ($d in $Validated51.DeviceRows53.Values) {
    if ($d[3] -cne 'f5267481806849cf' -or $d[4] -cne '61d47169dce53a3b' -or
        $d[5] -cne '64' -or $d[7] -ceq '0') { continue }
    $k=$d[2]; $s=$Validated51.Surface52[$k]; $crop=$Validated51.Raster52[$k].NativeCrop
    $entry=$sets[$k]; $repeat=$Validated51.Trials55[$k].Repeat
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$d[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $reason=$null
        if ($d[8] -cne 'Scored' -or !$s) { $reason='Unscored' }
        elseif ($s[9] -cne '1') { continue }
        elseif ($s[17] -cne '1' -or !$crop) { $reason='MissingPairs' }
        elseif ([int]$crop[10]+[int]$crop[11] -eq 0) { $reason='EmptyCrops' }
        elseif (!$repeat) { $reason='MissingControls' }
        elseif (!$entry) { $reason='MissingSets' }
        elseif (!(Test-PatrickPerspectiveGeometry56 $repeat) -or $repeat[19] -cne $repeat[21]) { $reason='RepeatFailed' }
        $fixed=($s -and $s[10] -ceq '1' -and $Validated51.Device[$k][9] -cnotin 'Conflict','Invalid')
        $passes=@{}; $geo=@{}; $comparable=$true
        if (!$reason) {
            foreach ($method in $methods) {
                $f=$entry[$method]
                $geo[$method]=Test-PatrickPerspectiveGeometry56 $f
                # A geometry match implies the same winding and fragment
                # population as Replay, including every hidden triangle.
                if ($geo[$method] -and ($f[18] -cne $repeat[18] -or $f[19] -cne $repeat[19] -or $f[27] -cne $repeat[27])) { return }
                $passes[$method]=($geo[$method] -and $f[19] -ceq $f[20])
                $comparable=$comparable -and $geo[$method]
            }
        }
        foreach ($method in $methods) {
            $tag="$id/$($d[7])/$method"
            if (!$models.ContainsKey($tag)) {
                $models[$tag]=New-PatrickPerspective56 $id $method $d[7]
                $epochs[$tag]=@{}
            }
            $m=$models[$tag]
            if ($reason -cin 'Unscored','MissingPairs','EmptyCrops') { $m.$reason++; continue }
            $m.CoveredCrops++
            if ($reason) { $m.$reason++; continue }
            $f=$entry[$method]; $m.Admitted++
            if (!$fixed) { $m.StaticMisses++ }
            if (!$geo[$method]) { $m.GeometryMisses++ }
            if ($f[19] -cne $f[20]) { $m.FieldMisses++ }
            $m.Fragments+=[long]$f[19]; $m.Near+=[long]$f[20]; $m.Exact+=[long]$f[21]
            $m.NearX+=[long]$f[24]; $m.NearY+=[long]$f[25]; $m.NearW+=[long]$f[26]
            $m.MaxPpm=[math]::Max($m.MaxPpm,[int]$f[22])
            if ($comparable) {
                $m.ComparableCrops++; $m.ComparableFragments+=[long]$f[19]
                $m.ComparableNear+=[long]$f[20]; $m.ComparableNearX+=[long]$f[24]
                $m.ComparableNearY+=[long]$f[25]; $m.ComparableNearW+=[long]$f[26]
                $m.WinsVsPacked+=[int]([int]$f[20] -gt [int]$entry.Packed[20])
                $m.LossesVsPacked+=[int]([int]$f[20] -lt [int]$entry.Packed[20])
            }
            if ($passes[$method]) { $m.FieldAndGeometryMatches++ }
            if ($m.LivePartner -and $passes[$m.LivePartner]) {
                $m.PartnerMatches++
                if ($passes[$method]) { $m.BothMatch++ }
            }
            if ($m.LiveInput -or !$fixed) { continue }
            if ($passes[$method]) {
                $m.GeneratedFull++; $epochs[$tag][$d[1]]=$true
                $m.GeneratedAtProbe+=[int]$f[23]
                $m.WithVertexCheck+=[int]($s[12] -ceq '7' -and $s[14] -cne 'Fail')
                if (!$passes.Packed) { $m.FullGained++ }
            } elseif ($passes.Packed) { $m.FullLost++ }
        }
    }
}
if (!$models.Count) { return }
foreach ($tag in $models.Keys) {
    $m=$models[$tag]; $key="$($m.Segment)/$($m.Method)"
    $m.FullEpochs=$epochs[$tag].Count
    $m.RepeatedFull=($m.FullEpochs -ge 2 -and !$m.Unscored -and !$m.MissingPairs -and $m.GeneratedFull -eq $m.CoveredCrops)
    if (!$groups.ContainsKey($key)) { $groups[$key]=New-PatrickPerspective56 $m.Segment $m.Method $null }
    $g=$groups[$key]
    foreach ($name in $counters) { $g.$name+=$m.$name }
    $g.MaxPpm=[math]::Max($g.MaxPpm,$m.MaxPpm)
    $g.RepeatedModels+=[int]$m.RepeatedFull
}
$models.Values | Sort-Object Segment,Model,Method | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment,Method | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($id in ($Validated51.Windows.Keys | Sort-Object)) {
    $p=$groups["$id/Packed"]
    if (!$p) { continue }
    $a=$groups["$id/GeneratedDirect"]; $b=$groups["$id/GeneratedSplit"]; $w=$groups["$id/GeneratedW"]
    Write-Host "  $id private perspective    Paired crops $($p.Admitted)/$($p.CoveredCrops)    Comparable fragments $($p.ComparableFragments)"
    Write-Host "    Full generated crops    Packed $($p.GeneratedFull)    Direct $($a.GeneratedFull)    Split $($b.GeneratedFull)    Explicit W $($w.GeneratedFull)"
}
