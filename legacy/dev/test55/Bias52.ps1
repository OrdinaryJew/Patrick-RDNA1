# Attribute precision on stored surfaces. Live-position relationships and
# post hoc heap coincidences are separate from the independent formulas.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test55-bias.csv'
$methodFile=Join-Path $Output 'test55-bias-methods.csv'
foreach ($file in $dest,$methodFile) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if (!$Validated51.Rows.Count -or !$Validated51.Windows.Count -or $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }
$raw=Join-Path $Output 'patrick-bias52.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Tried,Exact,Near,ResidualExact,ResidualNear,Residual2Ulp,LiveExact,LiveNear,PriorOffset,LiveOffset,PriorJitter,LiveJitter,StableBias,HeapOffset,HeapJitter,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[a-f0-9]{16},f5267481806849cf,61d47169dce53a3b,64,'+
    '(?:[1-9][0-9]{0,2},){2}(?:[0-9]{1,3},){3}(?:[0-7],){12}0\z'
$formulas=@('Prior residual in double precision','Prior residual in float32','Prior plus float32 motion',
    'Mean prior offset','Prior W-scaled offset','Direct XYW','Nearest heap word to prior offset',
    'Nearest heap word to prior W-scaled offset')
$labels=$header.Split(',')[11..22]
$remaining=$Validated51.Rows.Clone()
$axes=@{}
$methods=@{}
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
        $r=$remaining[$f[2]]
        if ($r.Count -ne 44 -or $r[9] -cne 'Scored' -or $r[12] -cne '1') { return }
        for ($j=0;$j -le 7;$j++) { if ($f[$j] -cne $r[$j]) { return } }
        $remaining.Remove($f[2])
        $tried=[int]$f[8]; $exact=[int]$f[9]; $near=[int]$f[10]
        if ($tried -gt 255 -or ($exact -band $near) -ne $exact -or ($near -band $tried) -ne $near -or
            ($tried -and ([int]$r[14] -band 3199)) -or
            ($tried -band 1 -and (([bool]($exact -band 1) -ne ($f[11] -ceq '7')) -or
                                   ([bool]($near -band 1) -ne ($f[12] -ceq '7'))))) { return }
        foreach ($pair in @(@(11,12),@(11,13),@(14,15),@(21,17),@(22,19))) {
            $a=[int]$f[$pair[0]]; $b=[int]$f[$pair[1]]
            if (($a -band $b) -ne $a) { return }
        }
        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$f[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $moving=[int]$r[15]
            $packed=$moving*[int]$r[18]
            for ($k=0;$k -lt 3;$k++) {
                $key="$id/$k"
                if (!$axes.ContainsKey($key)) {
                    $obj=[ordered]@{Segment=$id;Mode=$Validated51.Mode;Mesh=$f[3];Pixel=$f[4];ByteOffset=44+4*$k
                        Samples=0;Trials=0;Moving=0;PackedMoving=0;ExactOnlyWithLive=0;NearOnlyWithLive=0
                        LiveNeither=0;Skipped=0;AuthorizesReplay=$false
                        Scope='Live values only diagnose position error. Constant and W-scaled intervals can overlap. Heap coincidences are exploratory.'}
                    foreach ($label in $labels) { $obj[$label]=0 }
                    $axes[$key]=[pscustomobject]$obj
                }
                $o=$axes[$key]; $o.Samples++
                if (!($tried -band 1)) {continue}
                $o.Trials++; $o.Moving+=$moving; $o.PackedMoving+=$packed
                $bit=1 -shl $k
                for ($j=11;$j -le 22;$j++) {
                    if ([int]$f[$j] -band $bit) { $name=$labels[$j-11]; $o.$name++ }
                }
                if (([int]$f[14] -band $bit) -and !([int]$f[11] -band $bit)) { $o.ExactOnlyWithLive++ }
                if (([int]$f[15] -band $bit) -and !([int]$f[12] -band $bit)) { $o.NearOnlyWithLive++ }
                if (!(($bit -band [int]$f[17]) -or ($bit -band [int]$f[19]))) { $o.LiveNeither++ }
            }
            for ($j=0;$j -lt 8;$j++) {
                $key="$id/$j"
                $bit=1 -shl $j
                if (!$methods.ContainsKey($key)) {
                    $methods[$key]=[pscustomobject][ordered]@{Segment=$id;Mode=$Validated51.Mode;Method=$bit
                        Description=$formulas[$j];Trials=0;Exact=0;Near=0;ExactMoving=0;NearMoving=0
                        ExactPackedMoving=0;NearPackedMoving=0;ExactWithHits=0;ExactAtCenter=0
                        RepeatedExactModels=0;Skipped=0;AuthorizesReplay=$false
                        Scope='One fixed formula for the entire draw. Coverage uses the strict CPU position test before occlusion.'}
                }
                $tag="$key/$($f[7])"
                if (!$models.ContainsKey($tag)) { $models[$tag]=@{Key=$key;Failed=$false;Epochs=@{}} }
                $m=$models[$tag]
                if ($moving -and !($exact -band $bit)) { $m.Failed=$true }
                if (!($tried -band $bit)) { continue }
                $o=$methods[$key]; $o.Trials++
                if ($near -band $bit) { $o.Near++;$o.NearMoving+=$moving;$o.NearPackedMoving+=$packed }
                if ($exact -band $bit) {
                    $o.Exact++;$o.ExactMoving+=$moving;$o.ExactPackedMoving+=$packed
                    if ($packed -and ![int]$r[37] -and [int]$r[36]) {
                        $o.ExactWithHits++; $o.ExactAtCenter+=[int]$r[38]
                    }
                    if ($moving) { $m.Epochs[$f[1]]=$true }
                }
            }
        }
    }
} finally { $reader.Dispose() }
if ($remaining.Count -or !$axes.Count) { return }
foreach ($m in $models.Values) {
    if (!$m.Failed -and $m.Epochs.Count -ge 2) { $methods[$m.Key].RepeatedExactModels++ }
}
$axes.Values | Sort-Object Segment,ByteOffset | Export-Csv -LiteralPath $dest -NoTypeInformation
$methods.Values | Sort-Object Segment,Method | Export-Csv -LiteralPath $methodFile -NoTypeInformation
