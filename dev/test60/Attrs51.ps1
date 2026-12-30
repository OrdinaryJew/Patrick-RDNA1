# Consume the validated surface subset from Stream50. Never use the live
# comparisons to pick a method or fill in a missing column of a prediction.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test60-attrs.csv'
$detail=Join-Path $Output 'test60-attrs-methods.csv'
$words=Join-Path $Output 'test60-attrs-words.csv'
foreach ($file in $dest,$detail,$words) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if (!$Validated51.Rows.Count -or !$Validated51.Windows.Count -or $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }
$raw=Join-Path $Output 'patrick-attrs51.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Methods,Exact,Near,Best,MaxPpm,Word44,Word48,Word52,Live44,Live48,Live52,AffineMask,ConstantMask,FloatMask,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[a-f0-9]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){2}(?:[0-9]{1,10},){4}[0-9]{1,8},(?:[0-9]{1,7},){6}[0-7],[0-7],[0-7],0\z'
$methods=@('X -Y W','X Y W','X -Y -W','X Y -W','X W Y','X W -Y','X -Y Z','X Z W',
    'Homogeneous U V W','Screen U V 1/W','X/W -Y/W W','X/W Y/W W','X Y 1/W','X -Y 1/W',
    'X Y 2W','X Y W/2','Prior plus XYW motion','Prior plus X -Y W motion',
    'Carry previous XYW residual scaled by W','Prior scale and offset on XYW')
foreach ($offset in 32,96,160,224,288,416) { $methods+="View $offset X Y W"; $methods+="View $offset X -Y W" }
$relations=@('X','Y','Z','W','-X','-Y','-Z','-W','X/W','Y/W','Z/W','1/W','-X/W','-Y/W','-Z/W','-1/W',
    'Homogeneous U','Homogeneous V','Screen U','Screen V','2W','W/2')
$mode=$Validated51.Mode
$remaining=$Validated51.Rows.Clone()
$groups=@{}
$byMethod=@{}
$byWord=@{}
$models=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 4MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 300 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $r=$remaining[$f[2]]
        if ($r.Count -ne 44 -or $r[9] -cne 'Scored' -or $r[12] -cne '1') { return }
        for ($j=0;$j -le 7;$j++) { if ($f[$j] -cne $r[$j]) { return } }
        $remaining.Remove($f[2])
        # Use positive 64-bit operands to preserve the highest method bit.
        $tried=[long]$f[8]; $exact=[long]$f[9]; $near=[long]$f[10]; $best=[long]$f[11]; $ppm=[int]$f[12]
        $affine=[int]$f[19]; $constant=[int]$f[20]; $numeric=[int]$f[21]
        if ($tried -gt 4294967295L -or ($near -band $tried) -ne $near -or ($exact -band $near) -ne $exact -or
            ($best -band ($best-1)) -or ($best -band $tried) -ne $best -or ([bool]$best -ne [bool]$tried) -or
            ($exact -and (!($best -band $exact) -or $ppm)) -or ($near -and (!($best -band $near) -or $ppm -gt 11)) -or
            (!$tried -and $ppm) -or ($tried -and ($numeric -ne 7 -or ([int]$r[14] -band 3199))) -or
            ($numeric -band $affine) -ne $affine -or ($numeric -band $constant) -ne $constant) { return }
        for ($k=0;$k -lt 3;$k++) {
            $pred=[int]$f[13+$k]; $live=[int]$f[16+$k]
            if ($pred -gt 4194303 -or $live -gt 4194303 -or
                (($pred -or $live) -and !($numeric -band (1 -shl $k)))) { return }
        }

        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$f[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            if (!$groups.ContainsKey($id)) {
                $groups[$id]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$mode; Mesh=$f[3]; Pixel=$f[4]; Scored=0; Tried=0; Numeric=0; Affine=0
                    Moving=0; PackedMoving=0; AnyExact=0; AnyNear=0; ExactWithMotion=0; NearWithMotion=0
                    ExactWithGrid=0; ExactCovered=0; ExactCenter=0; RepeatModels=0; RepeatCenterModels=0
                    Skipped=0; AuthorizesReplay=$false
                    Scope='Exploratory surface methods. Repeats require one method across all scored moving views. Grid coverage precedes occlusion.'
                }
                for ($j=0;$j -lt $methods.Count;$j++) {
                    $byMethod["$id/$j"]=[pscustomobject][ordered]@{
                        Segment=$id; Mode=$mode; Method=([long]1 -shl $j); Description=$methods[$j]
                        Trials=0; Exact=0; Near=0; Best=0; MaxBestPpm=0; PackedMoving=0
                        ExactWithMotion=0; NearWithMotion=0; ExactWithGrid=0; ExactCovered=0; ExactCenter=0
                        RepeatModels=0; RepeatCenterModels=0; AuthorizesReplay=$false
                    }
                }
                for ($k=0;$k -lt 3;$k++) {
                    for ($j=0;$j -lt $relations.Count;$j++) {
                        $byWord["$id/$k/$j"]=[pscustomobject][ordered]@{
                            Segment=$id; Mode=$mode; ByteOffset=(44+4*$k); Bit=(1 -shl $j); Relation=$relations[$j]
                            Numeric=0; Affine=0; Constant=0; PredictedNear=0; LiveNear=0; NonconstantLiveNear=0
                            PackedMoving=0; PredictedNearWithMotion=0; LiveNearWithMotion=0; AuthorizesReplay=$false
                        }
                    }
                }
            }
            $g=$groups[$id]
            $moving=[int]$r[15]
            $packed=$moving*[int]$r[18]
            $grid=[int]($packed -and $r[37] -ceq '0')
            $covered=[int]($grid -and [int]$r[36] -gt 0)
            $center=$covered*[int]$r[38]
            $g.Scored++; $g.Moving+=$moving; $g.PackedMoving+=$packed
            if ($numeric -eq 7) { $g.Numeric++ }
            if ($affine -eq 7) { $g.Affine++ }
            if ($tried) { $g.Tried++ }
            if ($exact) {
                $g.AnyExact++; $g.ExactWithMotion+=$packed; $g.ExactWithGrid+=$grid
                $g.ExactCovered+=$covered; $g.ExactCenter+=$center
            }
            if ($near) { $g.AnyNear++; $g.NearWithMotion+=$packed }
            # A successful view cannot cancel a contradictory scored motion.
            if ($moving) {
                $key="$id/$($f[7])"
                if (!$models.ContainsKey($key)) {
                    $models[$key]=@{ Segment=$id; Common=4294967295L; Epochs=@{}; Center=0 }
                }
                $model=$models[$key]
                $model.Epochs[$f[1]]=$true
                $model.Center+=$center
                if ($grid) { $model.Common=$model.Common -band $exact } else { $model.Common=0L }
            }
            for ($j=0;$j -lt $methods.Count;$j++) {
                $bit=[long]1 -shl $j
                if (!($tried -band $bit)) { continue }
                $m=$byMethod["$id/$j"]
                $m.Trials++; $m.PackedMoving+=$packed
                if ($best -eq $bit) { $m.Best++; $m.MaxBestPpm=[math]::Max($m.MaxBestPpm,$ppm) }
                if ($near -band $bit) { $m.Near++; $m.NearWithMotion+=$packed }
                if ($exact -band $bit) {
                    $m.Exact++; $m.ExactWithMotion+=$packed; $m.ExactWithGrid+=$grid
                    $m.ExactCovered+=$covered; $m.ExactCenter+=$center
                }
            }
            for ($k=0;$k -lt 3;$k++) {
                $field=1 -shl $k
                if (!($numeric -band $field)) { continue }
                $pred=[int]$f[13+$k]; $live=[int]$f[16+$k]
                for ($j=0;$j -lt $relations.Count;$j++) {
                    $m=$byWord["$id/$k/$j"]
                    $m.Numeric++; $m.PackedMoving+=$packed
                    if ($affine -band $field) { $m.Affine++ }
                    if ($constant -band $field) { $m.Constant++ }
                    if ($pred -band $m.Bit) { $m.PredictedNear++; $m.PredictedNearWithMotion+=$packed }
                    if ($live -band $m.Bit) {
                        $m.LiveNear++; $m.LiveNearWithMotion+=$packed
                        if (!($constant -band $field)) { $m.NonconstantLiveNear++ }
                    }
                }
            }
        }
    }
} finally { $reader.Dispose() }
if ($remaining.Count -or !$groups.Count) { return }
foreach ($model in $models.Values) {
    if (!$model.Common -or $model.Epochs.Count -lt 2) { continue }
    $id=$model.Segment
    $groups[$id].RepeatModels++
    if ($model.Center) { $groups[$id].RepeatCenterModels++ }
    for ($j=0;$j -lt $methods.Count;$j++) {
        if ($model.Common -band ([long]1 -shl $j)) {
            $byMethod["$id/$j"].RepeatModels++
            if ($model.Center) { $byMethod["$id/$j"].RepeatCenterModels++ }
        }
    }
}
$byMethod.Values | Sort-Object Segment,Method | Export-Csv -LiteralPath $detail -NoTypeInformation
$byWord.Values | Sort-Object Segment,ByteOffset,Bit | Export-Csv -LiteralPath $words -NoTypeInformation
$groups.Values | Sort-Object Segment | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in $groups.Values) {
    Write-Host "  Surface attributes    Exact with matching motion $($g.ExactWithMotion)/$($g.PackedMoving)    Repeat models $($g.RepeatModels)    Center $($g.ExactCenter)"
}
