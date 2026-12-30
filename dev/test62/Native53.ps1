# Private indexed draws only. Reuse Device51 and Surface52's validated joins.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-native.csv'
$byModel=Join-Path $Output 'test62-native-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic' -or !$Validated51.Windows.Count -or !$Validated51.Device.Count -or
    $Validated51.DeviceRows53.Count -ne $Validated51.Device.Count -or
    !$Validated51.DeviceRows53.Count -or !$Validated51.Receipts52.Count -or
    !$Validated51.Surface52.Count -or !$Validated51.Raster52.Count) { return }

# Require both views for every raster input, even outside a manual window.
# A queued draw without any worker output is accounted for separately.
$raw=Join-Path $Output 'patrick-native53.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,View,Surface,Compared,Near,Exact,MaxPpm,Overlaps,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},'+
    '(?:f5267481806849cf,61d47169dce53a3b,64|443890ea4e874255,af0cbb33fc5c402f,56|674baed2c9ef9873,86077023d6c1ec62,48),'+
    '(?:[1-9][0-9]{0,2},){3}(?:Overview|NativeCrop),[01],(?:[0-9]{1,5},){3}[0-9]{1,8},[0-9]{1,5},0\z'
$native=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 1MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 220 -or $line -cnotmatch $pattern -or $native.Count -ge 2560) { return }
        $f=$line.Split(',')
        $k=$f[2]; $view=$f[9]; $key="$k/$view"
        $s=$Validated51.Surface52[$k]; $d=$Validated51.Receipts52[$k]; $pair=$Validated51.Raster52[$k]
        if ($native.ContainsKey($key) -or $pair.Count -ne 2 -or !$pair.ContainsKey($view) -or
            !$s -or $s[17] -cne '1' -or $s[9] -cne '1' -or !$d -or $d[8] -cne 'Scored' -or
            $d[11] -cne '1' -or $d[9] -cne $f[8] -or [int]$f[6] -lt 5 -or
            [int]$f[6] -gt 128 -or [int]$f[7] -gt 512 -or [int]$f[8] -gt 128) { return }
        $r=$pair[$view]
        for ($i=0;$i -le 9;$i++) {
            if ($f[$i] -cne $r[$i] -or ($i -lt 9 -and $f[$i] -cne $s[$i]) -or
                ($i -lt 8 -and $f[$i] -cne $d[$i])) { return }
        }
        # Depth is an independent comparison. Only mismatched primitive
        # masks and overlaps exclude common pixels from interpolation.
        $matched=[int]$r[10]-[int]$r[12]-[int]$r[14]
        $surface=$f[5] -ceq '64'
        $compared=[int]$f[11]; $near=[int]$f[12]; $exact=[int]$f[13]
        $ppm=[int]$f[14]; $overlap=[int]$f[15]
        if ([int]$f[10] -ne [int]$surface -or $overlap -gt $matched -or ($overlap -and [int]$f[8] -lt 2) -or
            ($surface -and $compared+$overlap -ne $matched) -or (!$surface -and $compared) -or
            $exact -gt $near -or $near -gt $compared -or ($exact -eq $compared -and $ppm) -or
            (($near -eq $compared) -ne ($ppm -le 10))) { return }
        $native[$key]=$f
    }
} finally { $reader.Dispose() }
if ($native.Count -ne 2*$Validated51.Raster52.Count) { return }

$groups=@{}; $models=@{}; $epochs=@{}
foreach ($d in $Validated51.DeviceRows53.Values) {
    $k=$d[2]; $stream=$Validated51.Device[$k]
    if (!$stream) { return }
    if ($d[7] -ceq '0') { continue }
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$d[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $family="$id/$($d[3])/$($d[4])"
        $tag="$family/$($d[7])"
        if (!$models.ContainsKey($tag)) {
            $models[$tag]=[pscustomobject][ordered]@{
                Segment=$id;Mesh=$d[3];Pixel=$d[4];Model=$d[7];Scored=0;Unscored=0;MissingFields=0
                Queued=0;NotQueued=0;Pairs=0;MissingPairs=0;StressPairs=0;CoveredCrops=0;CheckedCrops=0;FullCrops=0
                BothViewsChecked=0;Contradictions=0;CropEpochs=0;FullCropEpochs=0
                RepeatedCrop=$false;RepeatedFullCrop=$false;Skipped=0;SavedMs=$null;AuthorizesReplay=$false
            }
            $epochs[$tag]=@{Crop=@{};Full=@{}}
        }
        $m=$models[$tag]
        $conflict=($stream[9] -cin 'Invalid','Conflict' -or $d[8] -cin 'Stale','Indices','Conflict','Invalid')
        if ($d[8] -cne 'Scored') {
            $m.Unscored++
            if ($conflict) { $m.Contradictions++ }
            continue
        }
        $m.Scored++
        $s=$Validated51.Surface52[$k]
        if (!$s) {
            $m.MissingFields++
            if ($conflict) { $m.Contradictions++ }
            continue
        }
        $vertex=($s[10] -ceq '1' -and $s[12] -ceq '7' -and $s[14] -cne 'Fail')
        if ($s[9] -ceq '1' -and !$vertex) { $conflict=$true }
        $pair=$Validated51.Raster52[$k]
        if ($s[17] -cne '1' -or !$pair) {
            if ($s[17] -ceq '1') { $m.Queued++; $m.MissingPairs++ }
            elseif ($s[9] -ceq '1') { $m.NotQueued++ }
            if ($conflict) { $m.Contradictions++ }
            continue
        }
        $m.Queued++; $m.Pairs++
        $stress=($s[14] -ceq 'Fail')
        if ($stress) { $m.StressPairs++ }
        $checkedViews=0
        foreach ($view in 'Overview','NativeCrop') {
            $r=$pair[$view]; $f=$native["$k/$view"]
            $group="$family/$view"
            if (!$groups.ContainsKey($group)) {
                $groups[$group]=[pscustomobject][ordered]@{
                    Segment=$id;Mesh=$d[3];Pixel=$d[4];View=$view;Surface=$f[10];Pairs=0;Empty=0
                    StressPairs=0;StressGeometryMatches=0;GeometryMatches=0;WithVertexFields=0
                    Compared=0L;Near=0L;Exact=0L;MaxPpm=0;Overlaps=0L;OverlapOnly=0;FieldMisses=0
                    CheckedMatches=0;PartialMatches=0;FullMatches=0;BothViewsChecked=0
                    Unscored=0;MissingFields=0;NotQueued=0;MissingPairs=0
                    RepeatCropModels=0;RepeatFullCropModels=0;Skipped=0;SavedMs=$null;AuthorizesReplay=$false
                    Scope='Private draws before scene occlusion. NativeCrop uses the 1080p reference grid. Only single-triangle surface pixels have interpolated field checks.'
                }
            }
            $g=$groups[$group]; $g.Pairs++
            $g.Compared+=[long]$f[11]; $g.Near+=[long]$f[12]; $g.Exact+=[long]$f[13]
            $g.MaxPpm=[math]::Max($g.MaxPpm,[int]$f[14]); $g.Overlaps+=[long]$f[15]
            if ($stress) { $g.StressPairs++ }
            $empty=([int]$r[10]+[int]$r[11] -eq 0)
            $different=([int]$r[12]+[int]$r[13]+[int]$r[14]+[int]$r[15] -gt 0)
            $miss=([int]$f[12] -ne [int]$f[11])
            if ($miss) { $g.FieldMisses++ }
            if ($different -or $miss) { $conflict=$true }
            if ($empty) { $g.Empty++; continue }
            if ($view -ceq 'NativeCrop') { $m.CoveredCrops++ }
            if ($different) { continue }
            # A sparse grid can miss a small triangle. Require actual coverage
            # here. A failed vertex geometry check still blocks field credit.
            if ($stress) { $g.StressGeometryMatches++; continue }
            $g.GeometryMatches++
            if (!$vertex) { continue }
            $g.WithVertexFields++
            if ($f[10] -cne '1' -or $miss) { continue }
            if ([int]$f[11] -eq 0) { $g.OverlapOnly++; continue }
            $g.CheckedMatches++; $checkedViews++
            $full=([int]$f[15] -eq 0)
            if ($full) { $g.FullMatches++ } else { $g.PartialMatches++ }
            if ($view -ceq 'NativeCrop') {
                $m.CheckedCrops++; $epochs[$tag].Crop[$f[1]]=$true
                if ($full) { $m.FullCrops++; $epochs[$tag].Full[$f[1]]=$true }
            }
        }
        if ($checkedViews -eq 2) { $m.BothViewsChecked++ }
        if ($conflict) { $m.Contradictions++ }
    }
}
if (!$groups.Count) { return }
foreach ($tag in $models.Keys) {
    $m=$models[$tag]
    $m.CropEpochs=$epochs[$tag].Crop.Count; $m.FullCropEpochs=$epochs[$tag].Full.Count
    # Do not infer consistency from a selected subset when a moving draw
    # missed the queue, a worker result is missing, or a draw went unscored.
    $m.RepeatedCrop=($m.CropEpochs -ge 2 -and !$m.Contradictions -and !$m.Unscored -and
        !$m.NotQueued -and !$m.MissingPairs -and !$m.MissingFields)
    $m.RepeatedFullCrop=($m.RepeatedCrop -and $m.FullCropEpochs -ge 2)
    $family=$tag.Substring(0,$tag.LastIndexOf('/'))
    foreach ($view in 'Overview','NativeCrop') {
        $g=$groups["$family/$view"]
        if (!$g) { continue }
        $g.Unscored+=$m.Unscored; $g.MissingFields+=$m.MissingFields; $g.NotQueued+=$m.NotQueued
        $g.MissingPairs+=$m.MissingPairs; $g.BothViewsChecked+=$m.BothViewsChecked
        $g.RepeatCropModels+=[int]$m.RepeatedCrop; $g.RepeatFullCropModels+=[int]$m.RepeatedFullCrop
    }
}
$models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment,Mesh,View | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in $groups.Values) {
    if ($g.View -ceq 'NativeCrop' -and $g.Surface -ceq '1') {
        Write-Host "  Offscreen 1080p reference crops    All pixels checked and matched $($g.FullMatches)    Matches excluding overlaps $($g.PartialMatches)    Repeated full models $($g.RepeatFullCropModels)"
    }
}
