# An alternate interpolation plane on the same covered samples. Compare
# both directions and keep all original gates, including input warnings.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated57)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test60-fields.csv'
$detail=Join-Path $Output 'test60-fields-models.csv'
foreach ($file in $summary,$detail) { Assert-PlainPath $file; [IO.File]::Delete($file) }
$raw=Join-Path $Output 'patrick-fields59.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 2MB) { return }
if ($null -eq $Validated57) { $Validated57=& "$PSScriptRoot\Basis58.ps1" -Output $Output -PassThru59 }
if ($Validated57.Output -cne $Output -or !$Validated57.Anchor.Bound.Count -or
    !$Validated57.Basis.Count -or $null -eq $Validated57.Footprint) { return }
$proof=$Validated57.Anchor
$bytes=[IO.File]::ReadAllBytes($raw)
if (!$bytes.Length -or $bytes[-1] -ne 10) { return }
$lines=[IO.File]::ReadAllLines($raw)
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Seed,Current,Common,SnappedMismatch,SnappedUnknown,BothFail,SnappedOnly,UnroundedOnly,BothPass,Uncomparable,ChangedXY,Skipped'
if ($lines.Count -gt 4097 -or $lines[0] -cne $header) { return }
$records=@{}; $seeds=@{}
for ($i=1;$i -lt $lines.Count;$i++) {
    if ($lines[$i].Length -gt 320) { return }
    $f=$lines[$i].Split(',')
    if ($f.Count -ne 22 -or $f[21] -cne '0') { return }
    $id=$f[2]; $model=$f[8]; $b=$Validated57.Basis[$id]
    if (!$b -or $records.ContainsKey($id) -or ($f[0..9] -join ',') -cne ($b[0..9] -join ',') -or
        $f[10] -cnotin 'Original','Relative','Missing','Rejected','Unpackable' -or
        $f[11] -cnotin 'Original','Relative','Missing','Rejected' -or
        ($f[10] -cin 'Original','Relative') -ne ($b[22] -eq '1') -or
        ($f[11] -cin 'Original','Relative') -ne ($b[24] -eq '1') -or
        ($b[22] -eq '0' -and $f[11] -cne 'Missing') -or
        ($seeds.ContainsKey($model) -and $seeds[$model] -cne $f[10]) -or
        ($f[12..14] -join ',') -cne ($b[14,17,18] -join ',')) { return }
    foreach ($v in $f[15..20]) { if ($v -cnotmatch '\A(?:0|[1-9][0-9]{0,6})\z') { return } }
    $classified=[int]$f[15]+[int]$f[16]+[int]$f[17]+[int]$f[18]
    $failed=[int]$f[15]+[int]$f[16]
    if (($classified+[int]$f[19]+[int]$f[14]) -ne [int]$f[12] -or
        $failed -gt [int]$f[13] -or ($failed+[int]$f[19]) -lt [int]$f[13] -or
        [int]$f[20] -gt [int]$f[13]) { return }
    $seeds[$model]=$f[10]; $records[$id]=$f
}
$names=$header.Split(',')
$counters=@('Predictions','Missing','InputRisk','SeedRelative','CurrentRelative','SeedRejected','SeedUnpackable',
    'CurrentRejected','Invalid','Empty','Limited','Compared','OriginalMatch','UnroundedMatch',
    'Recovered','Regressed','Paired','RotationRuleMatch','PairedBasisMatch','PairedTranslationMatch')+$names[12..20]
function New-Fields59($segment,$a,$model) {
    $r=[ordered]@{Segment=$segment;Mesh=$a[3];Pixel=$a[4];Stride=$a[5]}
    if ($model) { $r.Model=$model; $r.Seed=$seeds[$model] }
    foreach ($name in $counters) { $r[$name]=0L }
    $r.Scope='Same pixel centers before occlusion. Rotation rule uses the recorded pose after retirement. No material test.'
    $r.AuthorizesReplay=$false; $r.Skipped=0; $r.SavedMs=$null
    return [pscustomobject]$r
}
$models=@{}; $groups=@{}
foreach ($a in $proof.Bound.Values) {
    if ($a[8] -cne 'Scored' -or $a[15] -ne '1' -or $a[17] -ne '1') { continue }
    $id=$a[2]; $model=$a[11]; $segment=$proof.SegmentOf[$id]
    $group="$segment/$($a[3])/$($a[4])"; $tag="$group/$model"
    if (!$models.ContainsKey($tag)) { $models[$tag]=New-Fields59 $segment $a $model }
    if (!$groups.ContainsKey($group)) { $groups[$group]=New-Fields59 $segment $a 0 }
    $r=$models[$tag]; $r.Predictions++
    $b=$Validated57.Basis[$id]; $f=$records[$id]
    if (!$f -or $proof.Seeds[$model] -cne $a[10]) { $r.Missing++; continue }
    if ($proof.Descriptors[$id].OtherRisk -eq '1' -or $proof.Descriptors[$a[10]].OtherRisk -eq '1') { $r.InputRisk++ }
    if ($f[10] -cin 'Relative','Rejected','Unpackable') { $r.('Seed'+$f[10])++ }
    if ($f[11] -cin 'Relative','Rejected') { $r.('Current'+$f[11])++ }
    $r.($f[9])++
    if ($b[9] -cne 'Compared') { continue }
    for ($j=12;$j -le 20;$j++) { $r.($names[$j])+=[long]$f[$j] }
    $old=$b[20] -ceq '1'
    $new=([int]$b[14] -gt 0 -and $b[25] -ceq '1' -and ($a[18,19] -join '') -ceq '11' -and
        ($b[12,13,15,16,18,26] -join '') -ceq '000000' -and ($f[15,17,19] -join '') -ceq '000')
    $r.OriginalMatch+=[int]$old; $r.UnroundedMatch+=[int]$new
    if ($old -and !$new -and $f[19] -eq '0') { $r.Regressed++ }
    if ($new -and !$old) { $r.Recovered++ }
    # Compare a fixed rotation rule only on matched pairs with pose evidence.
    # No pixel result selects which method to score.
    $t=$Validated57.Footprint[$id]; $audit=$Validated57.Audit.Records
    if ($t -and $t[9] -ceq 'Compared' -and $audit -and $audit[$id] -and $audit[$a[10]] -and $audit[$id][29] -eq '1') {
        $r.Paired++; $r.PairedBasisMatch+=[int]$old; $r.PairedTranslationMatch+=[int]$t[20]
        if ($audit[$id][30] -eq '1') { $r.RotationRuleMatch+=[int]$old }
        else { $r.RotationRuleMatch+=[int]$t[20] }
    }
}
if (!$groups.Count) { return }
foreach ($r in $models.Values) {
    $g=$groups["$($r.Segment)/$($r.Mesh)/$($r.Pixel)"]
    foreach ($key in $counters) { $g.$key+=$r.$key }
}
$models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $detail -NoTypeInformation
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $summary -NoTypeInformation
foreach ($g in $groups.Values) {
    Write-Host "  $($g.Mesh)    Field mismatches only after rounding $($g.SnappedOnly)    Only before rounding $($g.UnroundedOnly)    Both $($g.BothFail)"
}
