param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
& "$PSScriptRoot\Verify-Input57.ps1" -Root $Root -FootprintSeed57
$out=Join-Path $Root 'footprint 57'
$run=Join-Path $PSScriptRoot 'Basis58.ps1'
$raw=Join-Path $out 'patrick-basis58.txt'
$control=Join-Path $out 'patrick-footprint57.txt'
$summary=Join-Path $out 'test60-basis.csv'
$detail=Join-Path $out 'test60-basis-models.csv'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Reference,Generated,Lost,Added,Common,FacingMismatch,DepthMismatch,FieldMismatch,FieldUnknown,ExactFields,Full,Skipped'
$rows=@($header+',Packed,Stamp,PoseValid,Geometry,GridMismatch,MaxMilliPx,MaxDepthPpb,CpuGeometry,CpuCovered')
$old=@($header)
$ok='Compared,10,10,0,0,10,0,0,0,0,9,1,0'
$failed='Compared,10,10,0,0,10,0,0,1,0,9,0,0'
$empty='Empty,0,0,0,0,0,0,0,0,0,0,0,0'
foreach ($i in 2..5) {
    $tick=1767225600000L+$i
    $id=$i.ToString('x16')
    $start="$tick,$i,$id,e2bfb4680f41ceec,3c62430c3db42328,24,8,4,1"
    if ($i -gt 3) {
        $rows+="$start,$empty,1,1,1,1,0,0,0,1,0"
        $old+="$start,$empty"
    } else {
        $rows+="$start,$ok,1,1,1,1,0,250,10000,1,1"
        $state=if ($i -eq 3) { $failed } else { $ok }
        $old+="$start,$state"
    }
}
# Deliberately fail translation geometry on the rotated prediction. It
# must not veto the new method's two independently covered epochs.
$anchors=Get-Content "$out\patrick-anchor56.txt"
$anchors[3]=$anchors[3].Replace('250,10000,2,0,0,1,1,1,0,0','251,10000,0,0,0,0,0,0,0,0')
$anchors | Set-Content "$out\patrick-anchor56.txt" -Encoding ASCII
$old | Set-Content $control -Encoding ASCII
$rows | Set-Content $raw -Encoding ASCII
$shared=@{}
foreach ($name in 'Anchor56','Input57','Footprint57','Basis58') {
    & "$PSScriptRoot\$name.ps1" -Output $out -Validated57 $shared
}
$r=Import-Csv $summary
$m=Import-Csv $detail
if ($r.Paired -ne '2' -or $r.TranslationMatch -ne '1' -or $r.BasisMatch -ne '2' -or
    $r.Wins -ne '1' -or $r.Losses -ne '0' -or $r.RotatedPairs -ne '1' -or $r.RotatedWins -ne '1' -or
    $r.Empty -ne '2' -or $r.Stamp -ne '4' -or $r.RepeatedModels -ne '1' -or $r.InputRisk -ne '4' -or
    $m.CpuCovered -ne '2' -or $m.MatchEpochs -ne '2' -or $m.RepeatedCoverage -ne 'True' -or
    $m.AuthorizesReplay -ne 'False' -or $m.VerifiedRoad -ne 'False' -or $m.SavedMs -or $m.Skipped -ne '0') {
    throw "Bad paired comparison or unsupported replay claim $r $m"
}
$copy=$rows.Clone(); $copy[1]=$copy[1].Replace($ok,$failed)
$copy | Set-Content $raw -Encoding ASCII
& $run -Output $out
$m=Import-Csv $detail
if ($m.Losses -ne '1' -or $m.RotatedLosses -ne '0' -or $m.CpuOnly -ne '1' -or
    $m.FieldMismatch -ne '1' -or $m.RepeatedCoverage -ne 'False') { throw 'Pixel error hidden by CPU match' }
$old[0,1,3,4] | Set-Content $control -Encoding ASCII
$rows | Set-Content $raw -Encoding ASCII
& $run -Output $out
$m=Import-Csv $detail
if ($m.Paired -ne '1' -or $m.Wins -ne '0' -or $m.MissingControl -ne '1' -or
    $m.RepeatedCoverage -ne 'False') { throw 'An unpaired draw became a win' }
$old | Set-Content $control -Encoding ASCII
$rows[0..3] | Set-Content $raw -Encoding ASCII
& $run -Output $out -Validated57 $shared
$m=Import-Csv $detail
if ($m.Missing -ne '1' -or $m.RepeatedCoverage -ne 'False') { throw 'Missing prediction was credited' }
function Assert-RejectedBasis58 {
    & $run -Output $out -Validated57 $shared
    if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Inconsistent or truncated basis data accepted' }
}
foreach ($bad in '1=3','2=0000000000000001','5=48','8=2','9=Invalid','14=11','20=0','21=1',
    '22=0','23=0','24=0','25=0','26=1','27=251','28=10001','29=0','30=2') {
    $copy=$rows.Clone(); $fields=$copy[1].Split(','); $index,$v=$bad.Split('='); $fields[[int]$index]=$v
    $copy[1]=$fields -join ','
    $copy | Set-Content $raw -Encoding ASCII
    Assert-RejectedBasis58
}
$copy=$rows.Clone(); $copy[1]=$copy[1].Replace('10,10,0,0,10','11,11,0,0,11')
$copy | Set-Content $raw -Encoding ASCII
Assert-RejectedBasis58
($rows+$rows[2]) | Set-Content $raw -Encoding ASCII
Assert-RejectedBasis58
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedBasis58
$rows | Set-Content $raw -Encoding ASCII
$shared.Output='other capture'
Assert-RejectedBasis58
$anchors[5]=$anchors[5].Replace('Scored,','Conflict,').Replace('1,1,1,1,1,1,1,1,0,1,8,250,10000,2,0,0,1,1,1,0,0',
    '1,1,1,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0')
$anchors | Set-Content "$out\patrick-anchor56.txt" -Encoding ASCII
$rows[0..3] | Set-Content $raw -Encoding ASCII
$old[0..3] | Set-Content $control -Encoding ASCII
& $run -Output $out
$m=Import-Csv $detail
if ($m.SessionConflicts -ne '1' -or $m.MatchEpochs -ne '2' -or $m.RepeatedCoverage -ne 'False') {
    throw 'Conflicting model credited'
}
Write-Host 'Verified paired rotation comparisons, CPU differences, independent receipts, missing data and conflicts.'
