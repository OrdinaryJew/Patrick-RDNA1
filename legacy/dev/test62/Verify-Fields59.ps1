param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
& "$PSScriptRoot\Verify-Input57.ps1" -Root $Root -FootprintSeed57
$out=Join-Path $Root 'footprint 57'
$run=Join-Path $PSScriptRoot 'Fields59.ps1'
$raw=Join-Path $out 'patrick-fields59.txt'
$basis=Join-Path $out 'patrick-basis58.txt'
$control=Join-Path $out 'patrick-footprint57.txt'
$summary=Join-Path $out 'test62-fields.csv'
$detail=Join-Path $out 'test62-fields-models.csv'
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Reference,Generated,Lost,Added,Common,FacingMismatch,DepthMismatch,FieldMismatch,FieldUnknown,ExactFields,Full,Skipped'
$gpu=@($head+',Packed,Stamp,PoseValid,Geometry,GridMismatch,MaxMilliPx,MaxDepthPpb,CpuGeometry,CpuCovered')
$translation=@($head)
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Model,Status,Seed,Current,Common,SnappedMismatch,SnappedUnknown,BothFail,SnappedOnly,UnroundedOnly,BothPass,Uncomparable,ChangedXY,Skipped')
$ok='Compared,10,10,0,0,10,0,0,0,0,9,1,0'
$fail='Compared,10,10,0,0,10,0,0,2,0,8,0,0'
$empty='Empty,0,0,0,0,0,0,0,0,0,0,0,0'
foreach ($i in 2..5) {
    $prefix="$(1767225600000L+$i),$i,$($i.ToString('x16')),e2bfb4680f41ceec,3c62430c3db42328,24,8,4,1"
    if ($i -eq 2) {
        $gpu+="$prefix,$fail,1,1,1,1,0,1,30,1,0"
        $translation+="$prefix,$ok"
        $rows+="$prefix,Compared,Relative,Original,10,2,0,0,2,0,8,0,2,0"
    } elseif ($i -eq 3) {
        $gpu+="$prefix,$ok,1,1,1,1,0,1,30,1,1"
        $translation+="$prefix,$fail"
        $rows+="$prefix,Compared,Relative,Relative,10,0,0,0,0,1,9,0,0,0"
    } elseif ($i -eq 4) {
        $gpu+="$prefix,$fail,1,1,1,1,0,1,30,1,0"
        $translation+="$prefix,$fail"
        $rows+="$prefix,Compared,Relative,Original,10,2,0,1,0,0,8,1,0,0"
    } else {
        $gpu+="$prefix,$empty,1,1,1,1,0,1,30,1,0"
        $translation+="$prefix,$empty"
        $rows+="$prefix,Empty,Relative,Original,0,0,0,0,0,0,0,0,0,0"
    }
}
$rows | Set-Content $raw -Encoding ASCII
$gpu | Set-Content $basis -Encoding ASCII
$translation | Set-Content $control -Encoding ASCII
$shared=@{}
foreach ($step in 'Anchor56','Input57','Footprint57','Basis58','Fields59') {
    & "$PSScriptRoot\$step.ps1" -Output $out -Validated57 $shared
}
$r=Import-Csv $summary
$m=Import-Csv $detail
if ($r.Compared -ne '3' -or $r.Common -ne '30' -or $r.SeedRelative -ne '4' -or $r.CurrentRelative -ne '1' -or
    $r.SnappedOnly -ne '2' -or $r.BothFail -ne '1' -or $r.UnroundedOnly -ne '1' -or $r.Uncomparable -ne '1' -or
    $r.Empty -ne '1' -or $r.Recovered -ne '1' -or $r.Regressed -ne '1' -or $r.OriginalMatch -ne '1' -or
    $r.UnroundedMatch -ne '1' -or $r.RotationRuleMatch -ne '2' -or $r.Paired -ne '3' -or $r.InputRisk -ne '4' -or
    $m.Model -ne '1' -or $m.Seed -ne 'Relative' -or $m.AuthorizesReplay -ne 'False' -or $m.Skipped -ne '0' -or $m.SavedMs) {
    throw "Unexpected field comparison $r $m"
}
$rows[0..2] | Set-Content $raw -Encoding ASCII
& $run -Output $out
if ((Import-Csv $summary).Missing -ne '2') { throw 'Missing field observations hidden' }
function Assert-RejectedFields59 {
    & $run -Output $out -Validated57 $shared
    if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Malformed field evidence accepted' }
}
foreach ($bad in '1=4','2=0000000000000001','5=48','8=2','9=Empty','10=Original','10=Unpackable','11=Rejected',
    '12=11','13=1','14=1','15=-1','16=3','17=1','18=7','19=1','20=3','21=1') {
    $copy=$rows.Clone(); $fields=$copy[1].Split(','); $key,$value=$bad.Split('=')
    $fields[[int]$key]=$value; $copy[1]=$fields -join ','
    $copy | Set-Content $raw -Encoding ASCII
    Assert-RejectedFields59
}
($rows+$rows[2]) | Set-Content $raw -Encoding ASCII
Assert-RejectedFields59
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedFields59
$rows | Set-Content $raw -Encoding ASCII
$shared.Output='other capture'
Assert-RejectedFields59
Write-Host 'Verified subpixel comparisons, affine fallback, paired orientation rule and rejection of inconsistent or incomplete evidence.'
