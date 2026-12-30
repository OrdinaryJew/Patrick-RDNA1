# One row per fixed method and manual recording. Every scored f526 receipt
# needs a control. Live-position substitutions can never earn a draw match.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test54-precision.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
if (!$Validated51.Receipts52.Count -or !$Validated51.Surface52.Count -or !$Validated51.Windows.Count -or
    $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }
$raw=Join-Path $Output 'patrick-precision53.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }

$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Moving,Static,Tried,ExactPosition,Front,Clipped,Hits,Center,AxisMiss,ProjectionMiss,Numeric,ExactFields,NearFields,LivePacked,LiveMotion,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[a-f0-9]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){3}[01],[01],(?:(?:[0-9]|[12][0-9]|3[01]),){11}[0-3],[0-3],0\z'
$labels=@('Observed GPU','Packed local positions with FP64 projection','FP64 anchors with packed residual',
          'FP64 anchors with unrounded motion','Guarded affine anchors with unrounded motion')
$remaining=@{}
foreach ($receipt in $Validated51.Receipts52.Values) {
    if ($receipt[3] -ceq 'f5267481806849cf' -and $receipt[4] -ceq '61d47169dce53a3b') {
        $remaining[$receipt[2]]=$receipt
    }
}
if (!$remaining.Count -or $remaining.Count -gt 16384) { return }
$groups=@{}
$models=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 4MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 200 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $k=$f[2]
        $d=$remaining[$k]
        $s=$Validated51.Surface52[$k]
        if (!$d -or !$s -or $d[8] -cne 'Scored' -or $d[11] -cne '1') { return }
        $remaining.Remove($k)
        for ($j=0;$j -le 10;$j++) {
            if ($f[$j] -cne $s[$j] -or ($j -le 7 -and $f[$j] -cne $d[$j])) { return }
        }
        if ($f[8] -cne $d[9] -or $f[9] -cne $d[10]) { return }
        $tried=[int]$f[11]; $pos=[int]$f[12]; $front=[int]$f[13]; $clip=[int]$f[14]
        $hits=[int]$f[15]; $center=[int]$f[16]; $axes=[int]$f[17]; $projection=[int]$f[18]
        $numeric=[int]$f[19]; $exact=[int]$f[20]; $near=[int]$f[21]
        $geometry=$front -bor $clip
        $miss=$axes -bor $projection
        if (!($numeric -band 1) -or (($pos -bor $geometry -bor $miss -bor $numeric) -band (-bnot $tried)) -or
            ($front -band $clip) -or ($axes -band $projection) -or ($miss -band ($geometry -bor $pos)) -or
            ($hits -band $geometry) -ne $hits -or ($hits -band $center) -ne $center -or
            ($exact -band $near) -ne $exact -or ($near -band $numeric) -ne $near) { return }
        # Bits 4 and 8 share one geometry calculation. Compare every GPU
        # control to its validated device and surface receipts.
        for ($j=11;$j -le 18;$j++) { if (([int]$f[$j] -band 12) -notin 0,12) { return } }
        if (($pos -band 1) -ne [int]$d[13] -or
            [bool]($front -band 1) -ne ($s[14] -ceq 'Front') -or
            [bool]($clip -band 1) -ne ($s[14] -ceq 'Clipped') -or
            [bool]($hits -band 1) -ne ([int]$s[15] -gt 0) -or ($center -band 1) -ne [int]$s[16] -or
            [bool]($exact -band 1) -ne ($s[11] -ceq '7') -or [bool]($near -band 1) -ne ($s[12] -ceq '7')) { return }

        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$f[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $fixed=[int]$f[10]
            $passes=if ($fixed) { $geometry -band $near } else { 0 }
            $gpu=$passes -band 1
            for ($j=0;$j -lt $labels.Count;$j++) {
                $bit=1 -shl $j
                $tag="$id/$bit"
                if (!$groups.ContainsKey($tag)) {
                    $groups[$tag]=[pscustomobject][ordered]@{
                        Segment=$id;Mode=$Validated51.Mode;Mesh=$f[3];Pixel=$f[4];Method=$bit;Description=$labels[$j]
                        Scored=0;Moving=0;Tried=0;Numeric=0;Unavailable=0;FixedBytes=0;ExactPosition=0
                        Front=0;Clipped=0;AxisMiss=0;ProjectionMiss=0;OutsideBoundaryOrGridMiss=0
                        ExactFields=0;NearFields=0;FieldMiss=0;LiveWouldMatch=0;StillMissWithLive=0;LiveUnavailable=0
                        WithinTolerance=0;ExactDraws=0;ExactStream=0;WithHits=0;AtProbe=0
                        GpuWithinTolerance=0;Gained=0;Lost=0;GpuPassUnavailable=0;GainedAtProbe=0;LostAtProbe=0
                        RepeatedModels=0;Skipped=0;AuthorizesReplay=$false;SavedMs=$null
                        Scope='After Scored all counts use moving draws. Gained and Lost compare available methods with the GPU. Live substitutions only diagnose field misses.'
                    }
                }
                $g=$groups[$tag]
                $g.Scored++
                if ($f[9] -cne '1') { continue }
                $g.Moving++
                $g.FixedBytes+=$fixed
                $g.GpuWithinTolerance+=$gpu
                $modelKey="$tag/$($f[7])"
                if (!$models.ContainsKey($modelKey)) { $models[$modelKey]=@{Tag=$tag;Epochs=@{};Failed=$false} }
                $model=$models[$modelKey]
                if (!($passes -band $bit)) { $model.Failed=$true }
                if ($tried -band $bit) {
                    $g.Tried++
                    if ($pos -band $bit) { $g.ExactPosition++ }
                    if ($front -band $bit) { $g.Front++ }
                    elseif ($clip -band $bit) { $g.Clipped++ }
                    elseif ($axes -band $bit) { $g.AxisMiss++ }
                    elseif ($projection -band $bit) { $g.ProjectionMiss++ }
                    else { $g.OutsideBoundaryOrGridMiss++ }
                }
                if (!($numeric -band $bit)) {
                    $g.Unavailable++
                    $g.GpuPassUnavailable+=$gpu
                    continue
                }
                $g.Numeric++
                if ($exact -band $bit) { $g.ExactFields++ }
                if ($near -band $bit) { $g.NearFields++ }
                else {
                    $g.FieldMiss++
                    $live=if ($bit -ge 8) { [int]$f[23] } else { [int]$f[22] }
                    if ($live -ge 2) { $g.LiveWouldMatch++ }
                    elseif ($live -eq 1) { $g.StillMissWithLive++ }
                    else { $g.LiveUnavailable++ }
                }
                if ($passes -band $bit) {
                    $model.Epochs[$f[1]]=$true
                    $g.WithinTolerance++
                    if ($exact -band $bit) {
                        $g.ExactDraws++
                        if ($pos -band $bit) { $g.ExactStream++ }
                    }
                    if ($hits -band $bit) { $g.WithHits++ }
                    if ($center -band $bit) { $g.AtProbe++ }
                    if (!$gpu) {
                        $g.Gained++
                        if ($center -band $bit) { $g.GainedAtProbe++ }
                    }
                } elseif ($gpu) {
                    $g.Lost++
                    if ($center -band 1) { $g.LostAtProbe++ }
                }
            }
        }
    }
} finally { $reader.Dispose() }
if ($remaining.Count -or !$groups.Count) { return }
foreach ($model in $models.Values) {
    if (!$model.Failed -and $model.Epochs.Count -ge 2) { $groups[$model.Tag].RepeatedModels++ }
}
$groups.Values | Sort-Object Segment,Method | Export-Csv -LiteralPath $dest -NoTypeInformation
