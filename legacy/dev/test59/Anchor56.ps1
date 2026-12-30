# Compare preselected models with retired indirect singletons. Motion55's
# retrospective reference is independent and cannot establish preselection.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[switch]$PassThru57,[hashtable]$Validated57)
if ($null -ne $Validated57) { $Validated57.Clear() }
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\Evidence55.ps1"
$summary=Join-Path $Output 'test59-anchor.csv'
$detail=Join-Path $Output 'test59-anchor-models.csv'
foreach ($file in $summary,$detail) { Assert-PlainPath $file; if (!$PassThru57) { [IO.File]::Delete($file) } }
$meta=Note55 'active-profile.txt'
if ($meta.Generation -cne '59' -or $meta.ProfileGpu -cne 'True' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.Rendering59 -cne 'Candidate' -or $meta.FullRate -cne 'True' -or $meta.ShadowCuts -cne 'False' -or
    $meta.CoarseGpu -ceq 'True') { return }
$raw=Join-Path $Output 'patrick-anchor56.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 2MB) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Status,PriorEpoch,PriorInputId,Model,Packet,SameTopology,SameAttributes,Moving,Device,Stamp,Indices,Attributes,Axes,Clip,Projected,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,CpuPass,AffinePass,Full,Exact,Skipped'
$pairs=@{'e2bfb4680f41ceec/3c62430c3db42328'='24';'674baed2c9ef9873/86077023d6c1ec62'='48'}
$zero='0000000000000000'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[0-9a-f]{16},){3}(?:24|48),'+
    '(?:(?:0|[1-9][0-9]{0,2}),){2}(?:NoKey|Invalid|NoPose|Learned|Limited|Waiting|Conflict|Scored),'+
    '(?:0|[1-9][0-9]{0,19}),[0-9a-f]{16},(?:0|[1-9][0-9]{0,2}),(?:[01],){8}(?:[0-9]|1[0-5]),[01],'+
    '(?:0|[1-9][0-9]{0,2}),(?:(?:0|[1-9][0-9]{0,7}),){2}(?:(?:0|[1-9][0-9]{0,2}),){2}(?:[01],){5}0\z'
$records=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 320 -or $line -cnotmatch $pattern -or $records.Count -ge 4096) { return }
        $f=$line.Split(','); $id=$f[2]; $key=$f[3]+'/'+$f[4]
        $state=$f[8]; $prior=$f[9] -ne '0'; $model=[int]$f[11]
        $scored=$state -ceq 'Scored'; $vertices=[int]$f[6]; $triangles=[int]$f[7]
        $empty=$state -ceq 'Invalid' -and !$vertices -and !$triangles -and $f[12] -eq '0'
        if ($records.ContainsKey($id) -or $id -ceq $zero -or $pairs[$key] -cne $f[5] -or
            [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or $prior -ne ($f[10] -cne $zero) -or
            ($prior -and ([decimal]$f[9] -ge [decimal]$f[1] -or [string]::CompareOrdinal($f[10],$id) -ge 0)) -or
            ($prior -and $state -cnotin 'Scored','Conflict') -or ($scored -and !$prior) -or
            ($model -gt 0) -ne ($prior -or $state -ceq 'Learned') -or $model -gt 256 -or
            (!$empty -and ($vertices -lt 3 -or $vertices -gt 128 -or $triangles -gt 128 -or $vertices -gt 3*$triangles)) -or
            ($state -cin 'Learned','Scored' -and $vertices -lt 5) -or
            ($state -cin 'Learned','Limited','Scored' -and $f[12] -ne '1') -or
            ($state -ceq 'NoPose' -and $f[12] -ne '0') -or
            (!$prior -and ($f[13..17] -join '') -cne '00000') -or
            (!$scored -and $f[15] -ne '0') -or ($scored -and ($f[13,14] -join '') -cne '11') -or
            [int]$f[22] -gt $vertices -or [int]$f[25]+[int]$f[26] -gt 577 -or
            ($f[27] -eq '1' -and $f[25] -eq '0')) { return }
        $eligible=$scored -and $f[15] -eq '1'
        $valid=$scored -and $f[17] -eq '1' -and $f[20] -eq '0' -and $f[21] -eq '1' -and
            $f[22] -ceq $f[6] -and [int]$f[23] -le 250 -and [int]$f[24] -le 10000
        $full=$eligible -and $valid -and ($f[18,19] -join '') -ceq '11' -and $f[26] -eq '0'
        if (($f[30] -eq '1') -ne $full -or ($f[31] -eq '1' -and (!$full -or $f[23] -ne '0' -or $f[24] -ne '0')) -or
            (!$eligible -and ($f[28] -eq '1' -or $f[29] -eq '1')) -or
            ($f[16] -eq '0' -and $f[17] -ne '0') -or
            ((!$scored -or $f[17] -eq '0') -and ($f[18..27] -join '') -cne '0000000000') -or
            ($f[22] -eq '0' -and ($f[23] -ne '0' -or $f[24] -ne '0')) -or
            (!$valid -and ($f[25] -ne '0' -or $f[26] -ne '0'))) { return }
        $records[$id]=$f
    }
} finally { $reader.Dispose() }

$markers=@(Read-Targets55 'markers.csv')
$captures=@(Read-Targets55 'test59-capture.csv')
if (!$captures.Count -or $captures.Count -gt 24) { return }
$windows=@{}
foreach ($cap in $captures) {
    if (@($captures | Where-Object Segment -CEQ $cap.Segment).Count -ne 1) { return }
    $from=Get-ManualStart55 $cap
    if ($null -eq $from) { continue }
    $start=$from.ToUnixTimeMilliseconds()
    foreach ($t in $windows.Values) { if ([math]::Abs($t-$start) -lt 180000) { return } }
    $windows[$cap.Segment]=$start
}
if (!$windows.Count) { return }
$motion=Read-Motion55
$descriptors=Descriptor55
if (!$motion -or !$descriptors) { return }
$groups=@{}; $models=@{}
$counters='Joined','Packets','Learned','NoKey','Invalid','Limited','Waiting','NoPose','Conflict','Scored',
    'Preselected','MissingPrior','Linked','EarlierSegment','OtherRisk','Moving','Comparable','CpuPass','AffinePass',
    'Device','Stamp','Full','Exact','GridHits','GridMismatch','FullWithHits','FullCenter','Contradictions','MissingResult'
function New-AnchorTotals56($segment,$key,$model) {
    $mesh,$pixel=$key.Split('/')
    $row=[ordered]@{Segment=$segment;Mesh=$mesh;Pixel=$pixel;Stride=$pairs[$key]}
    if ($model) {
        $row.Model=$model; $row.FullEpochs=0; $row.SessionContradictions=0
        $row.RepeatedFull=$false; $row.RepeatedWithHits=$false
    }
    else {
        $row.MotionInputs=0; $row.MissingAnchor=0; $row.MissingMotion=0; $row.MissingProof=0; $row.MissingDescriptor=0
        $row.Models=0; $row.RepeatedModels=0; $row.RepeatedCoveredModels=0
        $row.Scope='Private pose tests before occlusion. Counts compare a prior model with retired output. Descriptor risk remains independent.'
    }
    foreach ($name in $counters) { $row[$name]=0L }
    $row.Skipped=0; $row.AuthorizesReplay=$false; $row.VerifiedRoad=$false; $row.SavedMs=$null
    return [pscustomobject]$row
}
# The model bank survives recorder segments in a process. Index prior
# observations across disjoint validated windows, then score each window.
$bound=@{}; $seeds=@{}; $segmentOf=@{}
foreach ($segment in $windows.Keys) {
    $start=$windows[$segment]
    $proof=Read-Window55 $start
    if (!$proof) { continue }
    foreach ($m in $motion.Values) {
        $key=$m[3]+'/'+$m[4]
        if ($pairs[$key] -cne $m[5] -or [long]$m[0] -lt $start -or [long]$m[0] -ge ($start+180000)) { continue }
        $group="$segment/$key"
        if (!$groups.ContainsKey($group)) { $groups[$group]=New-AnchorTotals56 $segment $key 0 }
        $g=$groups[$group]; $g.MotionInputs++
        if (!$records.ContainsKey($m[2])) { $g.MissingAnchor++ }
    }
    foreach ($f in $records.Values) {
        if ([long]$f[0] -lt $start -or [long]$f[0] -ge ($start+180000)) { continue }
        $id=$f[2]; $key=$f[3]+'/'+$f[4]; $group="$segment/$key"
        if (!$groups.ContainsKey($group)) { $groups[$group]=New-AnchorTotals56 $segment $key 0 }
        $g=$groups[$group]; $m=$motion[$id]; $d=$descriptors[$id]
        $identity=$f[0..5] -join ','
        if (!$m) { $g.MissingMotion++; continue }
        if (($m[0..5] -join ',') -cne $identity -or $m[8] -cne $f[6]) { return }
        if (!$proof.Indirect[$id]) { $g.MissingProof++; continue }
        if ($identity -cne $proof.Indirect[$id] -or ($f[6] -ne '0' -and ($f[6,7] -join ',') -cne $proof.Geometry[$id])) { return }
        if (!$d) { $g.MissingDescriptor++; continue }
        if (($d.UtcMs,$d.Epoch,$d.InputId,$d.Mesh,$d.Pixel,$d.Stride -join ',') -cne $identity -or $d.OtherRisk -cnotin '0','1') { return }
        $bound[$id]=$f; $segmentOf[$id]=$segment
        if ($f[8] -ceq 'Learned') {
            if ($seeds.ContainsKey($f[11])) { return }
            $seeds[$f[11]]=$id
        }
    }
}
$epochs=@{}; $conflicts=@{}
foreach ($segment in $windows.Keys) {
    foreach ($f in $bound.Values) {
        if ($segmentOf[$f[2]] -cne $segment) { continue }
        $id=$f[2]; $key=$f[3]+'/'+$f[4]; $group="$segment/$key"; $g=$groups[$group]
        $state=$f[8]; $g.Joined++; $g.$state++; $g.Packets+=[int]$f[12]
        if ($f[11] -eq '0') { continue }
        $tag="$group/$($f[11])"
        if (!$models.ContainsKey($tag)) {
            $models[$tag]=New-AnchorTotals56 $segment $key $f[11]
            $epochs[$tag]=@{Full=@{};Hits=@{}}
        }
        $row=$models[$tag]; $row.Joined++; $row.$state++; $row.Packets+=[int]$f[12]
        if ($state -ceq 'Learned') { continue }
        $row.Preselected++
        $base=$bound[$f[10]]
        if (!$base) { $row.MissingPrior++; continue }
        if ($seeds[$f[11]] -cne $f[10] -or $base[1] -cne $f[9] -or [long]$base[0] -gt [long]$f[0] -or
            ($base[3..5] -join ',') -cne ($f[3..5] -join ',') -or
            ($f[13] -ceq '1' -and ($base[6,7] -join ',') -cne ($f[6,7] -join ','))) { return }
        $row.Linked++
        if ($segmentOf[$base[2]] -cne $segment) { $row.EarlierSegment++ }
        if ($descriptors[$id].OtherRisk -eq '1' -or $descriptors[$base[2]].OtherRisk -eq '1') { $row.OtherRisk++ }
        if ($state -ceq 'Conflict') { $row.Contradictions++; $conflicts[$row.Model]++; continue }
        $row.Moving+=[int]$f[15]; $row.Device+=[int]$f[16]; $row.Stamp+=[int]$f[17]
        if (($f[12..15] -join '') -ceq '1111') { $row.Comparable++ }
        $row.CpuPass+=[int]$f[28]; $row.AffinePass+=[int]$f[29]
        $row.GridHits+=[int]$f[25]; $row.GridMismatch+=[int]$f[26]
        if ($f[30] -ceq '1') {
            $row.Full++; $row.Exact+=[int]$f[31]; $epochs[$tag].Full[$f[1]]=$true
            if ([int]$f[25]) { $row.FullWithHits++; $epochs[$tag].Hits[$f[1]]=$true }
            $row.FullCenter+=[int]$f[27]
        } elseif ($f[15] -eq '1') {
            if ($f[17] -eq '1') { $row.Contradictions++; $conflicts[$row.Model]++ }
            else { $row.MissingResult++ }
        }
    }
}
# A conflict anywhere in the validated session vetoes a repeat claim.
foreach ($tag in $epochs.Keys) {
    $row=$models[$tag]; $group="$($row.Segment)/$($row.Mesh)/$($row.Pixel)"; $g=$groups[$group]
    $row.FullEpochs=$epochs[$tag].Full.Count
    $row.SessionContradictions=[int]$conflicts[$row.Model]
    $row.RepeatedFull=($row.FullEpochs -ge 2 -and !$row.SessionContradictions -and !$row.MissingPrior -and !$row.MissingResult -and
        !$g.MissingProof -and !$g.MissingMotion -and !$g.MissingDescriptor -and !$g.MissingAnchor)
    $row.RepeatedWithHits=($row.RepeatedFull -and $epochs[$tag].Hits.Count -ge 2)
    $g.Models++; $g.RepeatedModels+=[int]$row.RepeatedFull; $g.RepeatedCoveredModels+=[int]$row.RepeatedWithHits
    foreach ($name in $counters) {
        if ($name -notin 'Joined','Packets','Learned','Conflict','Scored') { $g.$name+=$row.$name }
    }
}
if (!$groups.Count) { return }
$joined=@{Bound=$bound;SegmentOf=$segmentOf;Descriptors=$descriptors;Models=$models;Groups=$groups;Seeds=$seeds}
if ($PassThru57) { return $joined }
if ($null -ne $Validated57) { $Validated57.Output=$Output; $Validated57.Anchor=$joined }
if ($models.Count) { $models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $detail -NoTypeInformation }
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $summary -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment,Mesh)) {
    Write-Host "  $($g.Segment)    $($g.Mesh)    Linked $($g.Linked)/$($g.Preselected)    Moving comparisons $($g.Comparable)    CPU $($g.CpuPass)    Affine $($g.AffinePass)    GPU predictions matched $($g.Full)    With grid hits $($g.FullWithHits)    Repeated models $($g.RepeatedModels)"
}
