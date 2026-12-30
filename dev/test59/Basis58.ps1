# The GPU writes both predictions in one dispatch. A failed translation is
# evidence for the comparison, not a contradiction of the new prediction.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated57,[switch]$PassThru59)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test59-basis.csv'
$detail=Join-Path $Output 'test59-basis-models.csv'
foreach ($file in $summary,$detail) { Assert-PlainPath $file; if (!$PassThru59) { [IO.File]::Delete($file) } }
if ($null -ne $Validated57) { $Validated57.Remove('Basis') }
$reader=Join-Path $PSScriptRoot 'Footprint57.ps1'
$records=& $reader -Output $Output -ReadBasis58
if (!$records.Count) { return }
if ($null -eq $Validated57) { $Validated57=& $reader -Output $Output -PassThru57 }
if ($Validated57.Output -cne $Output -or !$Validated57.Anchor.Bound.Count -or
    $null -eq $Validated57.Footprint) { return }
$proof=$Validated57.Anchor
$audit=$Validated57.Audit.Records
$control=$Validated57.Footprint
$groups=@{}; $models=@{}; $epochs=@{}; $blocked=@{}; $conflicts=@{}
$counters='Predictions','Missing','MissingSeed','MissingControl','MissingInput','InputRisk','Packed','Stamp',
    'PoseValid','Geometry','CpuGeometry','CpuCovered','Invalid','Limited','Empty','Compared','CoveredMatch',
    'Lost','Added','Common','FacingMismatch','DepthMismatch','FieldMismatch','FieldUnknown','GridMismatch',
    'CpuOnly','GpuOnly','Paired','TranslationMatch','BasisMatch','Wins','Losses','RotatedPairs','RotatedWins','RotatedLosses'
function New-BasisTotals58($segment,$a,$model) {
    $r=[ordered]@{Segment=$segment;Mesh=$a[3];Pixel=$a[4];Stride=$a[5]}
    if ($model) {
        $r.Model=$model; $r.MatchEpochs=0; $r.SessionConflicts=0; $r.RepeatedCoverage=$false
    } else { $r.Models=0; $r.RepeatedModels=0 }
    foreach ($field in $counters) { $r[$field]=0L }
    $r.Scope='Wins and losses require covered samples for both methods. Rotation uses the recorded basis change. No material or occlusion test.'
    $r.Skipped=0; $r.AuthorizesReplay=$false; $r.VerifiedRoad=$false; $r.SavedMs=$null
    return [pscustomobject]$r
}
foreach ($a in $proof.Bound.Values) {
    $id=$a[2]; $model=$a[11]; $segment=$proof.SegmentOf[$id]
    $group="$segment/$($a[3])/$($a[4])"; $tag="$group/$model"
    $b=$records[$id]; $t=$control[$id]
    if ($a[8] -ceq 'Conflict' -and $model -ne '0') { $conflicts[$model]++ }
    if ($a[8] -cne 'Scored' -or $a[15] -ne '1' -or $a[17] -ne '1') {
        if ($b) { return }
        if ($a[8] -ceq 'Scored' -and $a[15] -eq '1') { $blocked[$model]=1 }
        continue
    }
    if (!$groups.ContainsKey($group)) { $groups[$group]=New-BasisTotals58 $segment $a 0 }
    if (!$models.ContainsKey($tag)) {
        $models[$tag]=New-BasisTotals58 $segment $a $model
        $epochs[$tag]=@{}
    }
    $r=$models[$tag]; $r.Predictions++
    if (!$t) { $r.MissingControl++; $blocked[$model]=1 }
    if (!$b) { $r.Missing++; $blocked[$model]=1; continue }
    $match=($b[25] -eq '1' -and ($a[18,19] -join '') -ceq '11' -and [int]$b[14] -gt 0 -and
        ($b[12,13,15,16,17,18,26] -join '') -ceq '0000000')
    if (($a[0..7] -join ',') -cne ($b[0..7] -join ',') -or $b[8] -cne $model -or
        ($b[20] -eq '1') -ne $match -or ($b[30] -eq '1' -and $a[19] -ne '1') -or
        ($a[18] -ne '1' -and ($b[9] -cne 'Invalid' -or ($b[25..30] -join '') -ne '000000'))) { return }
    if ($proof.Seeds[$model] -cne $a[10]) { $r.MissingSeed++; $blocked[$model]=1; continue }
    if ($proof.Descriptors[$id].OtherRisk -eq '1' -or $proof.Descriptors[$a[10]].OtherRisk -eq '1') { $r.InputRisk++ }
    $rotated=$false
    if (!$audit -or !$audit[$id] -or !$audit[$a[10]] -or $audit[$id][29] -ne '1') {
        $r.MissingInput++; $blocked[$model]=1
    } else { $rotated=$audit[$id][30] -eq '1' }
    $r.Packed+=[int]$b[22]; $r.Stamp+=[int]$b[23]; $r.PoseValid+=[int]$b[24]
    $r.Geometry+=[int]$b[25]; $r.GridMismatch+=[int]$b[26]
    $r.CpuGeometry+=[int]$b[29]; $r.CpuCovered+=[int]$b[30]
    $r.($b[9])++
    if ($b[9] -cin 'Invalid','Limited' -or ($t -and $t[9] -cin 'Invalid','Limited')) { $blocked[$model]=1 }
    if ($t -and $b[9] -cin 'Compared','Empty' -and $t[9] -cin 'Compared','Empty' -and $t[10] -cne $b[10]) { return }
    if ($b[25] -ne '1' -or $a[19] -ne '1' -or $b[26] -ne '0') { $blocked[$model]=1 }
    if ($b[9] -cne 'Compared') { continue }
    $r.Lost+=[long]$b[12]; $r.Added+=[long]$b[13]; $r.Common+=[long]$b[14]
    $r.FacingMismatch+=[long]$b[15]; $r.DepthMismatch+=[long]$b[16]
    $r.FieldMismatch+=[long]$b[17]; $r.FieldUnknown+=[long]$b[18]
    if ($match) {
        $r.CoveredMatch++; $epochs[$tag][$a[1]]=1
        if ($b[30] -eq '0') { $r.GpuOnly++ }
    } else {
        $blocked[$model]=1
        if ($b[30] -eq '1') { $r.CpuOnly++ }
    }
    if (!$t -or $t[9] -cne 'Compared') { continue }
    $r.Paired++; $r.TranslationMatch+=[int]$t[20]; $r.BasisMatch+=[int]$match
    if ($rotated) { $r.RotatedPairs++ }
    if ($match -and $t[20] -eq '0') { $r.Wins++; if ($rotated) { $r.RotatedWins++ } }
    if (!$match -and $t[20] -eq '1') { $r.Losses++; if ($rotated) { $r.RotatedLosses++ } }
}
foreach ($tag in $models.Keys) {
    $r=$models[$tag]
    $group="$($r.Segment)/$($r.Mesh)/$($r.Pixel)"
    $base=$proof.Groups[$group]; $g=$groups[$group]
    if (!$base) { return }
    $r.MatchEpochs=$epochs[$tag].Count
    $r.SessionConflicts=[int]$conflicts[$r.Model]
    $r.RepeatedCoverage=($r.MatchEpochs -ge 2 -and !$r.SessionConflicts -and !$blocked[$r.Model] -and
        !$base.MissingProof -and !$base.MissingAnchor -and !$base.MissingMotion -and !$base.MissingDescriptor)
    $g.Models++; $g.RepeatedModels+=[int]$r.RepeatedCoverage
    foreach ($field in $counters) { $g.$field+=$r.$field }
}
if (!$groups.Count) { return }
$Validated57.Basis=$records
if ($PassThru59) { return $Validated57 }
$models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $detail -NoTypeInformation
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $summary -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment,Mesh)) {
    Write-Host "  $($g.Segment)    $($g.Mesh)    Paired $($g.Paired)    Basis wins $($g.Wins)    Losses $($g.Losses)    Changed basis $($g.RotatedPairs)    Repeated models $($g.RepeatedModels)"
}
