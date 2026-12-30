# Compare fixed 1080p reference pixel centers within each triangle. The software model
# cannot establish material behavior, scene visibility or safe replay.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated57,[switch]$PassThru57,[switch]$ReadBasis58)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test62-footprint.csv'
$detail=Join-Path $Output 'test62-footprint-models.csv'
if (!$ReadBasis58 -and !$PassThru57) {
    if ($null -ne $Validated57) { $Validated57.Remove('Footprint') }
    foreach ($file in $summary,$detail) { Assert-PlainPath $file; [IO.File]::Delete($file) }
}
# Both methods use the same raster counters, bounds and accounting rules.
$leaf=if ($ReadBasis58) { 'patrick-basis58.txt' } else { 'patrick-footprint57.txt' }
$raw=Join-Path $Output $leaf
Assert-PlainPath $raw
if (![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 2MB) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Reference,Generated,Lost,Added,Common,FacingMismatch,DepthMismatch,FieldMismatch,FieldUnknown,ExactFields,Full,Skipped'
$names=$header.Split(',')
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?!0000000000000000,)(?:[a-f0-9]{16},){3}(?:24|48),'+
    '(?:[1-9][0-9]{0,2},){3}(?:Invalid|Limited|Empty|Compared),(?:(?:0|[1-9][0-9]{0,6}),){10}[01],0'
if ($ReadBasis58) {
    $header+=',Packed,Stamp,PoseValid,Geometry,GridMismatch,MaxMilliPx,MaxDepthPpb,CpuGeometry,CpuCovered'
    $pattern+=',(?:[01],){4}(?:0|[1-9][0-9]{0,2}),(?:(?:0|[1-9][0-9]{0,7}),){2}[01],[01]'
}
$pattern+='\z'
$bytes=[IO.File]::ReadAllBytes($raw)
if (!$bytes.Length -or $bytes[-1] -ne 10) { return }
$lines=[IO.File]::ReadAllLines($raw)
if ($lines.Count -gt 4097 -or $lines[0] -cne $header) { return }
$records=@{}
for ($i=1;$i -lt $lines.Count;$i++) {
    if ($lines[$i].Length -gt 320 -or $lines[$i] -cnotmatch $pattern) { return }
    $f=$lines[$i].Split(',')
    $id=$f[2]
    $common=[int]$f[14]
    $work=$common+[int]$f[12]+[int]$f[13]
    if ($records.ContainsKey($id) -or [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or
        [int]$f[6] -gt 128 -or [int]$f[7] -gt 128 -or [int]$f[8] -gt 256 -or
        $work -gt 1048576 -or ($work -gt 0) -ne ($f[9] -ceq 'Compared') -or
        [int]$f[10] -ne ($common+[int]$f[12]) -or [int]$f[11] -ne ($common+[int]$f[13]) -or
        [int]$f[15] -gt $common -or [int]$f[16] -gt $common -or
        ([int]$f[17]+[int]$f[18]+[int]$f[19]) -gt $common -or
        ($f[20] -eq '1' -and (!$common -or ($f[12,13,15,16,17,18] -join '') -ne '000000'))) { return }
    if ($ReadBasis58 -and (
        ($f[22] -eq '0' -and ($f[23,24] -join '') -ne '00') -or
        (($f[23,24] -join '') -ne '11' -and ($f[9] -cne 'Invalid' -or ($f[25..28] -join '') -ne '0000')) -or
        [int]$f[26] -gt 577 -or ($f[26] -ne '0' -and $f[25] -ne '1') -or
        ($f[25] -eq '1' -and ([int]$f[27] -gt 250 -or [int]$f[28] -gt 10000)) -or
        ($f[29] -eq '1' -and $f[24] -ne '1') -or ($f[30] -eq '1' -and $f[29] -ne '1')
    )) { return }
    $records[$id]=$f
}
if ($ReadBasis58) { return $records }
# Require the independently validated seed, motion and descriptor joins.
if ($null -eq $Validated57) {
    $proof=& "$PSScriptRoot\Anchor56.ps1" -Output $Output -PassThru57
    if (!$proof.Bound.Count) { return }
    $audit=& "$PSScriptRoot\Input57.ps1" -Output $Output -PassThru57
} elseif ($Validated57.Output -ceq $Output -and $Validated57.Anchor.Bound.Count) {
    $proof=$Validated57.Anchor
    $audit=$Validated57.Audit
} else { return }
$groups=@{}; $models=@{}; $epochs=@{}; $blocks=@{}
$counters=@('Predictions','Missing','MissingSeed','Invalid','Limited','Empty','Compared','WithoutGridHit',
    'CoveredMatch','Failed','GridPassFailed','MissingInput','FilterMatch','FilterFailure','InputRisk','BothCopiesMatch')+$names[10..19]
function New-Footprint57($segment,$a,$model) {
    $r=[ordered]@{Segment=$segment;Mesh=$a[3];Pixel=$a[4];Stride=$a[5]}
    if ($model) {
        $r.Model=$model; $r.MatchEpochs=0; $r.FilterMatchEpochs=0
        $r.SessionContradictions=0; $r.RepeatedCoverage=$false; $r.RepeatedWithFilter=$false
    } else { $r.Models=0; $r.RepeatedModels=0; $r.RepeatedFilterModels=0 }
    foreach ($c in $counters) { $r[$c]=0L }
    $r.Scope='CPU sample centers per primitive on the 1080p reference grid. Filter tests pass and constants only. No material shader or occlusion.'
    $r.Skipped=0; $r.AuthorizesReplay=$false; $r.VerifiedRoad=$false; $r.SavedMs=$null
    return [pscustomobject]$r
}
foreach ($a in $proof.Bound.Values) {
    $id=$a[2]; $model=$a[11]; $segment=$proof.SegmentOf[$id]
    $group="$segment/$($a[3])/$($a[4])"; $tag="$group/$model"
    $f=$records[$id]
    if ($a[8] -cne 'Scored' -or $a[15] -ne '1' -or $a[17] -ne '1') {
        if ($f) { return }
        continue
    }
    if (!$groups.ContainsKey($group)) { $groups[$group]=New-Footprint57 $segment $a 0 }
    if (!$models.ContainsKey($tag)) {
        $models[$tag]=New-Footprint57 $segment $a $model
        $epochs[$tag]=@{Matched=@{};Filtered=@{}}
    }
    $row=$models[$tag]; $row.Predictions++
    if (!$f) { $row.Missing++; $blocks[$model]=1; continue }
    $match=($a[30] -eq '1' -and [long]$f[14] -gt 0 -and ($f[12,13,15,16,17,18] -join '') -ceq '000000')
    if (($a[0..7] -join ',') -cne ($f[0..7] -join ',') -or $f[8] -cne $model -or ($f[20] -eq '1') -ne $match) { return }
    if ($proof.Seeds[$model] -cne $a[10]) { $row.MissingSeed++; $blocks[$model]=1; continue }
    $row.($f[9])++
    if ($f[9] -cin 'Invalid','Limited') { $blocks[$model]=1; continue }
    if ($f[9] -ceq 'Empty') { continue }
    for ($j=10;$j -le 19;$j++) { $row.($names[$j])+=[long]$f[$j] }
    if ($a[25] -eq '0') { $row.WithoutGridHit++ }
    if ($match) { $row.CoveredMatch++; $epochs[$tag].Matched[$a[1]]=1 }
    else {
        $blocks[$model]=1; $row.Failed++
        if ($a[30] -eq '1') { $row.GridPassFailed++ }
    }
    if ($proof.Descriptors[$id].OtherRisk -eq '1' -or $proof.Descriptors[$a[10]].OtherRisk -eq '1') { $row.InputRisk++ }
    if (!$audit.Records) { $row.MissingInput++; continue }
    $now=$audit.Records[$id]; $seed=$audit.Records[$a[10]]
    if (!$now -or !$seed -or ($now[16,17,18,19,21,24] -join '') -cne '111111' -or $seed[24] -ne '1') {
        $row.MissingInput++; continue
    }
    if ($now[23] -eq '1') {
        if ($match) {
            $row.FilterMatch++; $epochs[$tag].Filtered[$a[1]]=1
            if ($now[28] -eq '1' -and $seed[28] -eq '1') { $row.BothCopiesMatch++ }
        } else { $row.FilterFailure++ }
    }
}
foreach ($tag in $models.Keys) {
    $r=$models[$tag]; $base=$proof.Models[$tag]
    if (!$base) { return }
    $r.MatchEpochs=$epochs[$tag].Matched.Count
    $r.FilterMatchEpochs=$epochs[$tag].Filtered.Count
    $r.SessionContradictions=$base.SessionContradictions
    $r.RepeatedCoverage=($base.RepeatedFull -and !$blocks[$r.Model] -and $r.MatchEpochs -ge 2)
    $r.RepeatedWithFilter=($r.RepeatedCoverage -and !$r.MissingInput -and $r.FilterMatchEpochs -ge 2)
    $g=$groups["$($r.Segment)/$($r.Mesh)/$($r.Pixel)"]
    $g.Models++; $g.RepeatedModels+=[int]$r.RepeatedCoverage; $g.RepeatedFilterModels+=[int]$r.RepeatedWithFilter
    foreach ($c in $counters) { $g.$c+=$r.$c }
}
if (!$groups.Count) { return }
if ($PassThru57) { return @{Output=$Output;Anchor=$proof;Audit=$audit;Footprint=$records} }
if ($null -ne $Validated57) { $Validated57.Footprint=$records }
$models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $detail -NoTypeInformation
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $summary -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment,Mesh)) {
    Write-Host "  $($g.Segment)    $($g.Mesh)    Covered matches $($g.CoveredMatch)/$($g.Compared)    Empty $($g.Empty)    Repeated models $($g.RepeatedModels)    Also passed filter $($g.RepeatedFilterModels)"
}
