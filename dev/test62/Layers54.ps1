# 1080p reference crop only. The private layer draws run after the T53 measurement.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
if ($null -ne $Validated51) {
    [void]$Validated51.Remove('Layers54')
    [void]$Validated51.Remove('Counts54')
}
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-layers.csv'
$byModel=Join-Path $Output 'test62-layers-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic' -or !$Validated51.Windows.Count -or !$Validated51.Device.Count -or
    $Validated51.DeviceRows53.Count -ne $Validated51.Device.Count -or !$Validated51.Receipts52.Count -or
    !$Validated51.Surface52.Count -or !$Validated51.Raster52.Count) { return }

# Overflow can be on either side of the symmetric difference, or on
# common pixels. Check that at least one allocation fits every counter.
function Test-PatrickCounts54($f,$crop) {
    if ($f[10] -ceq '0') {
        return ($f[9] -ceq 'Affine' -and ($f[11..24] -join '') -ceq '00000000000000')
    }
    $reference=[int]$f[11]; $generated=[int]$f[12]; $lost=[int]$f[13]; $added=[int]$f[14]
    $face=[int]$f[15]; $depth=[int]$f[16]; $overflow=[int]$f[17]; $multi=[int]$f[18]
    $fragments=[int]$f[19]; $near=[int]$f[20]; $exact=[int]$f[21]; $ppm=[int]$f[22]; $center=[int]$f[23]
    $common=$reference-$lost
    if ($reference -ne [int]$crop[10] -or $reference+$added -gt 57600 -or $common -lt 0 -or
        $common -ne $generated-$added -or $overflow -gt $reference+$added -or $face -gt $common -or
        $exact -gt $near -or $near -gt $fragments -or $fragments -gt 460800 -or
        ($exact -eq $fragments -and $ppm) -or (($near -eq $fragments) -ne ($ppm -le 10))) { return $false }
    if ($f[9] -ceq 'Packed' -and ($generated -ne [int]$crop[11] -or $lost -ne [int]$crop[12] -or
        $added -ne [int]$crop[13])) { return $false }

    # Each matching pixel has one fragment, plus 1..(limit-1) extras
    # per multilayer pixel. Depth errors do not remove field comparisons.
    $limit=[math]::Min(8,[int]$f[8])
    if ($multi -and $limit -lt 2) { return $false }
    $minMatched=[math]::Max($common-$face-$overflow,$fragments-($limit-1)*$multi)
    $minMatched=[math]::Max($minMatched,[math]::Max($multi,$depth+$center))
    $maxMatched=[math]::Min($common-$face-[math]::Max(0,$overflow-$lost-$added),$fragments-$multi)
    if ($minMatched -gt $maxMatched -or $near -lt $center) { return $false }
    if ($center -and $maxMatched -eq $multi -and
        $near -lt [math]::Max(2,$fragments-($multi-1)*$limit)) { return $false }
    return $true
}

$raw=Join-Path $Output 'patrick-layers54.txt'
Assert-PlainPath $raw
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Method,Available,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Overflow,Multilayer,Fragments,Near,Exact,MaxPpm,Center,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){3}(?:Packed|Affine),[01],(?:(?:0|[1-9][0-9]{0,4}),){8}'+
    '(?:(?:0|[1-9][0-9]{0,5}),){3}(?:0|[1-9][0-9]{0,7}),[01],0\z'
$layers=@{}
if ([IO.File]::Exists($raw)) {
    $reader=[IO.File]::OpenText($raw)
    try {
        if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 1MB) { return }
        [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($reader.BaseStream.ReadByte() -ne 10) { return }
        [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return }
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($line.Length -gt 240 -or $line -cnotmatch $pattern) { return }
            $f=$line.Split(','); $k=$f[2]; $method=$f[9]
            $s=$Validated51.Surface52[$k]; $d=$Validated51.Receipts52[$k]
            $gpu=$Validated51.DeviceRows53[$k]; $pair=$Validated51.Raster52[$k]; $stream=$Validated51.Device[$k]
            if (!$s -or $s[17] -cne '1' -or $s[9] -cne '1' -or !$d -or !$gpu -or !$stream -or
                $d[8] -cne 'Scored' -or $d[9] -cne $f[8] -or $d[10] -cne '1' -or $d[11] -cne '1' -or
                $gpu[9] -cne $d[9] -or $gpu[10] -cne '1' -or $gpu[11] -cne '1' -or
                $pair.Count -ne 2 -or !$pair.Overview -or !$pair.NativeCrop -or
                $pair.NativeCrop[9] -cne 'NativeCrop' -or $pair.Overview[9] -cne 'Overview' -or
                [int]$f[6] -lt 5 -or [int]$f[6] -gt 128 -or [int]$f[7] -gt 512 -or [int]$f[8] -gt 128) { return }
            $crop=$pair.NativeCrop
            for ($j=0;$j -le 8;$j++) {
                if ($f[$j] -cne $crop[$j] -or $f[$j] -cne $pair.Overview[$j] -or $f[$j] -cne $s[$j] -or
                    ($j -lt 8 -and ($f[$j] -cne $d[$j] -or $f[$j] -cne $stream[$j])) -or
                    $gpu[$j] -cne $d[$j]) { return }
            }
            if ([int]$crop[10]+[int]$crop[11] -eq 0 -or !(Test-PatrickCounts54 $f $crop)) { return }
            if (!$layers.ContainsKey($k)) {
                if ($layers.Count -ge 1280) { return }
                $layers[$k]=@{}
            }
            if ($layers[$k].ContainsKey($method)) { return }
            $layers[$k][$method]=$f
        }
    } finally { $reader.Dispose() }
}
# A complete pair may be missing if the second pass never ran. A single
# method row, even outside the manual window, is a malformed comparison.
foreach ($entry in $layers.Values) { if ($entry.Count -ne 2) { return } }
$Validated51.Layers54=$layers
$Validated51.Counts54=${function:Test-PatrickCounts54}

# Start with device inputs, rather than the subset that reached the worker.
# Keep Packed vertex evidence separate from either layer comparison.
$methods='Packed','Affine'
$counters='Scored','Unscored','MissingFields','Moving','NotQueued','MissingPairs','EmptyCrops','CoveredCrops',
    'MissingLayers','Unavailable','Available','EmptyVariants','Nonempty','FullMatches','Misses','WithVertexCheck',
    'MultilayerMatches','CenterMatches','AtProbe','Gained','Lost','GainedAtProbe','LostAtProbe','PackedPassUnavailable',
    'StaticMisses','TopologyMisses','DepthMisses','FieldMisses','OverflowCrops','Contradictions',
    'ReferencePixels','GeneratedPixels','LostPixels','AddedPixels','FaceMismatch','DepthMismatch','Overflow',
    'Multilayer','Fragments','Near','Exact'
function New-PatrickLayerTotals54($id,$method,$model) {
    $row=[ordered]@{Segment=$id;Mesh='f5267481806849cf';Pixel='61d47169dce53a3b';Method=$method}
    if ($model) { $row.Model=$model }
    foreach ($name in $counters) { $row[$name]=0L }
    $row.MaxPpm=0
    if ($model) {
        $row.FullEpochs=0; $row.ProbeEpochs=0; $row.RepeatedFull=$false; $row.RepeatedAtProbe=$false
    } else {
        $row.RepeatFullModels=0; $row.RepeatProbeModels=0
        $row.Scope='Private crops from the 1080p reference grid before scene occlusion. AtProbe requires a full match. Gains and losses compare available Affine to Packed.'
    }
    $row.Skipped=0; $row.SavedMs=$null; $row.AuthorizesReplay=$false
    return [pscustomobject]$row
}
$models=@{}; $groups=@{}; $epochs=@{}
foreach ($d in $Validated51.DeviceRows53.Values) {
    if ($d[3] -cne 'f5267481806849cf' -or $d[4] -cne '61d47169dce53a3b' -or
        $d[5] -cne '64' -or $d[7] -ceq '0') { continue }
    $k=$d[2]; $stream=$Validated51.Device[$k]
    if (!$stream) { return }
    $s=$Validated51.Surface52[$k]; $pair=$Validated51.Raster52[$k]; $entry=$layers[$k]
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$d[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $packedFull=$false; $packedProbe=$false
        foreach ($method in $methods) {
            $tag="$id/$method/$($d[7])"
            if (!$models.ContainsKey($tag)) {
                $models[$tag]=New-PatrickLayerTotals54 $id $method $d[7]
                $epochs[$tag]=@{Full=@{};Probe=@{}}
            }
            $m=$models[$tag]
            $conflict=($stream[9] -cin 'Invalid','Conflict' -or $d[8] -cin 'Stale','Indices','Conflict','Invalid')
            if ($conflict) { $m.Contradictions++ }
            if ($d[8] -cne 'Scored') { $m.Unscored++; continue }
            $m.Scored++
            if (!$s) { $m.MissingFields++; continue }
            if ($s[9] -cne '1') { continue }
            $m.Moving++
            $fixed=($s[10] -ceq '1')
            if (!$fixed) {
                $m.StaticMisses++
                if (!$conflict) { $m.Contradictions++; $conflict=$true }
            }
            if ($s[17] -cne '1') { $m.NotQueued++; continue }
            if ($pair.Count -ne 2 -or !$pair.NativeCrop -or !$pair.Overview) { $m.MissingPairs++; continue }
            if ([int]$pair.NativeCrop[10]+[int]$pair.NativeCrop[11] -eq 0) { $m.EmptyCrops++; continue }
            $m.CoveredCrops++
            if (!$entry) { $m.MissingLayers++; continue }
            $f=$entry[$method]
            if ($f[10] -ceq '0') {
                $m.Unavailable++
                if ($packedFull) { $m.PackedPassUnavailable++ }
                continue
            }
            $m.Available++
            $m.ReferencePixels+=[long]$f[11]; $m.GeneratedPixels+=[long]$f[12]
            $m.LostPixels+=[long]$f[13]; $m.AddedPixels+=[long]$f[14]
            $m.FaceMismatch+=[long]$f[15]; $m.DepthMismatch+=[long]$f[16]
            $m.Overflow+=[long]$f[17]; $m.Multilayer+=[long]$f[18]
            $m.Fragments+=[long]$f[19]; $m.Near+=[long]$f[20]; $m.Exact+=[long]$f[21]
            $m.MaxPpm=[math]::Max($m.MaxPpm,[int]$f[22])
            if ([int]$f[11]+[int]$f[12] -eq 0) { $m.EmptyVariants++; continue }
            $m.Nonempty++
            $topology=([int]$f[13]+[int]$f[14]+[int]$f[15] -eq 0)
            $depth=($f[16] -ceq '0'); $bounded=($f[17] -ceq '0')
            $fields=($f[19] -ceq $f[20])
            if (!$topology) { $m.TopologyMisses++ }
            if (!$depth) { $m.DepthMisses++ }
            if (!$bounded) { $m.OverflowCrops++ }
            if (!$fields) { $m.FieldMisses++ }
            $center=($f[23] -ceq '1')
            if ($center) { $m.CenterMatches++ }
            $full=($fixed -and $topology -and $depth -and $bounded -and $fields -and [int]$f[19] -gt 0)
            $probe=($full -and $center)
            if ($full) {
                $m.FullMatches++; $epochs[$tag].Full[$d[1]]=$true
                if ($s[12] -ceq '7' -and $s[14] -cne 'Fail') { $m.WithVertexCheck++ }
                if ([int]$f[18]) { $m.MultilayerMatches++ }
                if ($probe) { $m.AtProbe++; $epochs[$tag].Probe[$d[1]]=$true }
            } else {
                $m.Misses++
                if (!$conflict) { $m.Contradictions++ }
            }
            if ($method -ceq 'Packed') {
                $packedFull=$full; $packedProbe=$probe
            } else {
                $m.Gained+=[int]($full -and !$packedFull); $m.Lost+=[int]($packedFull -and !$full)
                $m.GainedAtProbe+=[int]($probe -and !$packedProbe); $m.LostAtProbe+=[int]($packedProbe -and !$probe)
            }
        }
    }
}
if (!$models.Count) { return }
foreach ($tag in $models.Keys) {
    $m=$models[$tag]
    $m.FullEpochs=$epochs[$tag].Full.Count; $m.ProbeEpochs=$epochs[$tag].Probe.Count
    $m.RepeatedFull=($m.FullEpochs -ge 2 -and !$m.Contradictions -and !$m.Unscored -and !$m.MissingFields -and
        !$m.NotQueued -and !$m.MissingPairs -and !$m.MissingLayers -and !$m.Unavailable -and !$m.EmptyVariants)
    $m.RepeatedAtProbe=($m.RepeatedFull -and $m.ProbeEpochs -ge 2)
    $key="$($m.Segment)/$($m.Method)"
    if (!$groups.ContainsKey($key)) { $groups[$key]=New-PatrickLayerTotals54 $m.Segment $m.Method $null }
    $g=$groups[$key]
    foreach ($name in $counters) { $g.$name+=$m.$name }
    $g.MaxPpm=[math]::Max($g.MaxPpm,$m.MaxPpm)
    $g.RepeatFullModels+=[int]$m.RepeatedFull; $g.RepeatProbeModels+=[int]$m.RepeatedAtProbe
}
$models.Values | Sort-Object Segment,Model,Method | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment,Method | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment,Method)) {
    Write-Host "  $($g.Segment) private $($g.Method) crops    Full $($g.FullMatches)/$($g.Nonempty)    Misses $($g.Misses)    At probe $($g.AtProbe)    Missing layers $($g.MissingLayers)    Unavailable $($g.Unavailable)"
    if ($g.Method -ceq 'Affine') {
        Write-Host "    Against Packed    Gained $($g.Gained)    Lost $($g.Lost)    Repeated full models $($g.RepeatFullModels)"
    }
}
