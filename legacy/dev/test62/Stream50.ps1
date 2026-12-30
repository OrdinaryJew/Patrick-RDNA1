# Held-out PC vertex stream audit. Live data is a reference, never an input to the predictor.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"

$dest=Join-Path $Output 'test62-stream.csv'
$details=Join-Path $Output 'test62-stream-methods.csv'
$byModel=Join-Path $Output 'test62-stream-models.csv'
foreach ($file in $dest,$details,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }

# This also produces the Test 49 reference reports. Its one-to-one template
# join and capture clock validation include rows outside the manual window.
$validated=@{}
if ($null -ne $Validated51) { $Validated51.Clear() }
$rows51=@{}
$surface51=@{}
$center51=@{}
& "$PSScriptRoot\Proof49.ps1" -Output $Output -Validated50 $validated
if (!$validated.Rows.Count -or !$validated.Windows.Count) { return }
$raw=Join-Path $Output 'patrick-stream50.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Origin,Status,Triangles,Packet,BeforeScore,SameTopology,ChangedWords,Moving,FactorTried,FactorPassed,PackedPassed,ExactPosition,Axes,Clip,Projected,MaxPpm,MaxMilliPx,MaxDepthPpb,AttrTrials,AttrExact,AttrNear,BestAttr,BestPpm,ExactWords,NearWords,DeltaMask,PrimaryExact,PrimaryNear,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped,CameraTried,CameraPassed'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},[0-9]{1,3},(?:0|[1-9][0-9]{0,2}),'+
    '(?:None|Legacy|Prior),(?:NoLocator|NoPrior|NoPacket|Unavailable|Conflict|Invalid|Scored),[0-9]{1,3},'+
    '(?:[01],){3}[0-9]{1,4},(?:[01],){5}[0-9]{1,2},[01],[0-9]{1,3},(?:[0-9]{1,8},){3}'+
    '(?:[0-9]{1,4},){4}[0-9]{1,8},(?:[0-9]{1,4},){3}[01],[01],[0-9]{1,3},[0-9]{1,3},[01],[01],[01],0,[0-9]{1,9},[0-9]{1,9}\z'
$names=@('Prior plus origin shift','Prior minus origin shift','World position','Negative world position',
    'Clip XYW','Clip XYZ','World direction','Negative world direction','Subtract then add (float32)',
    'Add rounded delta (float32)','Earlier matrix XYW','Later matrix XYW')
$groups=@{}
$models=@{}
$epochs=@{}
$methods=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 4MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 420 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $r=$validated.Rows[$f[2]]
        if (!$r) { return }
        $validated.Rows.Remove($f[2])
        for ($j=0;$j -le 6;$j++) { if ($f[$j] -cne $r[$j]) { return } }
        if ($f[10] -cne $r[30] -or $f[11] -cne $r[10] -or
            [int]$f[16] -ne (([int]$r[15] -band 256) -shr 8) -or
            [int]$f[17] -ne (([int]$r[16] -band 256) -shr 8)) { return }
        $stride=[int]$f[5]; $vertices=[int]$f[6]; $model=[int]$f[7]; $origin=$f[8]; $status=$f[9]
        $triangles=[int]$f[10]; $packet=[int]$f[11]; $before=[int]$f[12]; $same=[int]$f[13]
        $changed=[int]$f[14]; $moving=[int]$f[15]; $packed=[int]$f[18]; $pos=[int]$f[19]
        $axes=[int]$f[20]; $clip=[int]$f[21]; $projected=[int]$f[22]
        $ppm=[int]$f[23]; $px=[int]$f[24]; $depth=[int]$f[25]
        $trials=[int]$f[26]; $exact=[int]$f[27]; $near=[int]$f[28]; $best=[int]$f[29]; $attrPpm=[int]$f[30]
        $exactWords=[int]$f[31]; $nearWords=[int]$f[32]; $delta=[int]$f[33]
        $primary=[int]$f[34]; $approx=[int]$f[35]; $hits=[int]$f[36]; $mis=[int]$f[37]
        $center=[int]$f[38]; $complete=[int]$f[39]; $stream=[int]$f[40]
        $camTrials=[int]$f[42]; $camPass=[int]$f[43]
        if ($camTrials -gt 134217727 -or ($camTrials -band (1 -shl 22)) -or
            ($camPass -band $camTrials) -ne $camPass -or
            ($camTrials -and ($status -cne 'Scored' -or !$moving -or $packed))) { return }
        $wordLimit=(1 -shl (($stride-16) -shr 2))-1
        if ($model -gt 512 -or (($model -eq 0) -ne ($origin -ceq 'None')) -or
            $changed -gt $wordLimit -or $axes -gt 15 -or $projected -gt $vertices -or
            $trials -gt 4095 -or ($exact -band $near) -ne $exact -or ($near -band $trials) -ne $near -or
            ($best -band ($best-1)) -or ($best -band $trials) -ne $best -or
            $nearWords -gt $wordLimit -or $delta -gt $wordLimit -or ($exactWords -band $nearWords) -ne $exactWords -or
            $primary -ne ($exact -band 1) -or $approx -ne ($near -band 1) -or $hits+$mis -gt 577 -or
            ($center -and !$hits) -or (!$packed -and ($hits -or $mis)) -or
            $complete -ne [int]($status -ceq 'Scored' -and $same -and $moving -and $packed -and $primary -and !$mis) -or
            $stream -ne [int]($complete -and $pos)) { return }
        if ($status -ceq 'Scored') {
            # Position evidence survives an unavailable attribute predictor.
            if (!$model -or !$packet -or !$before -or !$same -or ([bool]$trials -ne [bool]$best) -or
                (!$trials -and ($nearWords -or $delta -or $attrPpm)) -or
                $packed -ne [int](!$axes -and $clip -and $projected -eq $vertices -and $px -le 250 -and $depth -le 10000) -or
                ([bool]($best -band $exact) -ne ($exactWords -eq $wordLimit)) -or
                ([bool]($best -band $near) -ne ($nearWords -eq $wordLimit))) { return }
        } elseif ($trials -or $exactWords -or $nearWords -or $center -or $hits -or $mis -or
            (($packed -or $pos -or $moving) -and $status -cne 'Invalid')) { return }

        if ($null -ne $Validated51) {
            $rows51[$f[2]]=$f
            $center51[$f[2]]=[int]$r[29]
            if ($status -ceq 'Scored' -and $r[8] -ceq 'Surface') { $surface51[$f[2]]=$f }
        }
        foreach ($id in $validated.Windows.Keys) {
            $dt=[long]$f[0]-$validated.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $key="$id/$($f[3])/$($f[4])/$stride"
            if (!$groups.ContainsKey($key)) {
                $groups[$key]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$validated.Mode; Mesh=$f[3]; Pixel=$f[4]; Stride=$stride; Path=$r[8]
                    Samples=0; Packets=0; BeforeScore=0; NoLocator=0; NoPrior=0; NoPacket=0; Unavailable=0
                    Conflict=0; Invalid=0; Scored=0; SameTopology=0; ChangedDraws=0; ChangedWordMask=0
                    FactorTried=0; FactorPassed=0; CameraTriedDraws=0; CameraPassedDraws=0; Moving=0; PackedPassed=0; PackedMoving=0; ExactPosition=0
                    PrimaryExact=0; PrimaryNear=0; AnyExact=0; AnyNear=0; AlternativeExactOnly=0
                    PackedWithChangedAttributes=0; PackedCenter=0; Center=0; GridHits=0; GridMismatch=0
                    Complete=0; CompleteCenter=0; CompleteWithHits=0; CompleteVertices=0; CompleteTriangles=0; ExactStream=0
                    ReferenceCenter=0; CenterMissingPacket=0; CenterMissingModel=0; CenterUnscored=0
                    CenterStationary=0; CenterPositionFailed=0; CenterAttributeFailed=0
                    CenterGridFailed=0; CenterUnconfirmed=0; CenterConfirmed=0
                    ConsistentPackedModels=0; ConsistentCompleteModels=0; ConsistentCompleteCenterModels=0
                    ContradictedPackedModels=0; ContradictedCompleteModels=0; Skipped=0; AuthorizesReplay=$false; SavedMs=$null
                    Scope='Prior models evaluated against the original output. Center and grid checks precede occlusion. No measured skips or recovered time.'
                }
            }
            $g=$groups[$key]
            $g.Samples++; $g.$status++; $g.Packets+=$packet; $g.BeforeScore+=$before; $g.SameTopology+=$same
            if ($camTrials) { $g.CameraTriedDraws++ }
            if ($camPass) { $g.CameraPassedDraws++ }
            $g.FactorTried+=[int]$f[16]; $g.FactorPassed+=[int]$f[17]
            if ($changed) { $g.ChangedDraws++; $g.ChangedWordMask=$g.ChangedWordMask -bor $changed }
            # Count every original draw at the road probe, even when there
            # was no stored mesh or usable packet. Assign one outcome per draw.
            # The live probe requires all three vertices within the depth range.
            if ($r[29] -ceq '1') {
                $g.ReferenceCenter++
                if (!$packet) { $g.CenterMissingPacket++ }
                elseif (!$model) { $g.CenterMissingModel++ }
                elseif ($status -cne 'Scored') { $g.CenterUnscored++ }
                elseif (!$moving) { $g.CenterStationary++ }
                elseif (!$packed) { $g.CenterPositionFailed++ }
                elseif (!$primary) { $g.CenterAttributeFailed++ }
                elseif ($mis) { $g.CenterGridFailed++ }
                elseif (!$center) { $g.CenterUnconfirmed++ }
                else { $g.CenterConfirmed++ }
            }
            if (!$model) { continue }
            $tag="$key/$model"
            if (!$models.ContainsKey($tag)) {
                $models[$tag]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$validated.Mode; Mesh=$f[3]; Pixel=$f[4]; Stride=$stride; Path=$r[8]
                    Model=$model; Origin=$origin; Samples=0; Conflicts=0; Unscored=0; Scored=0; Moving=0
                    PackedPassed=0; PackedMoving=0; PackedEpochs=0; PackedCenter=0; ChangedDraws=0
                    PrimaryExact=0; PrimaryNear=0; CommonExactMethods=0; CommonNearMethods=0; CommonExactWords=0
                    ConstantDeltaMask=0; GridHits=0; GridMismatch=0; MaxMilliPx=0; MaxDepthPpb=0
                    Complete=0; CompleteEpochs=0; CompleteCenter=0; ExactStream=0
                    ConsistentPacked=$false; ConsistentComplete=$false; ContradictedPacked=$false
                    ContradictedComplete=$false; AuthorizesReplay=$false
                }
                $epochs[$tag]=@{Packed=@{};Complete=@{}}
            }
            $obs=$models[$tag]
            if ($obs.Origin -cne $origin) { return }
            $obs.Samples++
            if ($changed) { $obs.ChangedDraws++ }
            if ($status -ceq 'Conflict') { $obs.Conflicts++ }
            if ($status -cne 'Scored') { $obs.Unscored++; continue }
            if (!$obs.Scored) {
                $obs.CommonExactMethods=$exact; $obs.CommonNearMethods=$near
                $obs.CommonExactWords=$exactWords; $obs.ConstantDeltaMask=$delta
            } else {
                $obs.CommonExactMethods=$obs.CommonExactMethods -band $exact
                $obs.CommonNearMethods=$obs.CommonNearMethods -band $near
                $obs.CommonExactWords=$obs.CommonExactWords -band $exactWords
                $obs.ConstantDeltaMask=$obs.ConstantDeltaMask -band $delta
            }
            $obs.Scored++
            $obs.MaxMilliPx=[math]::Max($px,$obs.MaxMilliPx)
            $obs.MaxDepthPpb=[math]::Max($depth,$obs.MaxDepthPpb)
            $good=[int]($moving -and $packed)
            foreach ($obj in $g,$obs) {
                $obj.Moving+=$moving; $obj.PackedPassed+=$packed; $obj.PackedMoving+=$good
                $obj.PackedCenter+=$good*$center; $obj.PrimaryExact+=$primary; $obj.PrimaryNear+=$approx
                $obj.GridHits+=$hits; $obj.GridMismatch+=$mis; $obj.Complete+=$complete
                $obj.CompleteCenter+=$complete*$center; $obj.ExactStream+=$stream
            }
            if ($good) { $epochs[$tag].Packed[$f[1]]=$true }
            if ($complete) { $epochs[$tag].Complete[$f[1]]=$true }
            $g.Center+=$center; $g.ExactPosition+=$pos; $g.CompleteVertices+=$complete*$vertices
            $g.CompleteTriangles+=$complete*$triangles
            if ($complete -and $hits) { $g.CompleteWithHits++ }
            if ($changed -and $good) { $g.PackedWithChangedAttributes++ }
            if ($exact) { $g.AnyExact++; if (!$primary) { $g.AlternativeExactOnly++ } }
            if ($near) { $g.AnyNear++ }
            for ($j=0;$j -lt 12;$j++) {
                $bit=1 -shl $j
                if (!($trials -band $bit)) { continue }
                $mk="$key/$bit"
                if (!$methods.ContainsKey($mk)) {
                    $name=if ($r[8] -ceq 'Template') { 'Stored attributes' } else { $names[$j] }
                    $methods[$mk]=[pscustomobject][ordered]@{
                        Segment=$id;Mode=$validated.Mode;Mesh=$f[3];Pixel=$f[4];Stride=$stride;Path=$r[8]
                        Method=$bit;Description=$name;Preselected=($bit -eq 1);Trials=0;Exact=0;Near=0
                        ExactWithPackedMotion=0;WithGridMatch=0;Best=0;MaxBestPpm=0;AuthorizesReplay=$false
                    }
                }
                $m=$methods[$mk]
                $m.Trials++
                if ($near -band $bit) { $m.Near++ }
                if ($exact -band $bit) {
                    $m.Exact++
                    if ($good) { $m.ExactWithPackedMotion++; if (!$mis) { $m.WithGridMatch++ } }
                }
                if ($best -eq $bit) { $m.Best++; $m.MaxBestPpm=[math]::Max($attrPpm,$m.MaxBestPpm) }
            }
        }
    }
} finally { $reader.Dispose() }
if ($validated.Rows.Count -or !$groups.Count) { return }
if ($null -ne $Validated51) {
    $Validated51.Windows=$validated.Windows
    $Validated51.Mode=$validated.Mode
    $Validated51.Rows=$surface51
    $Validated51.Device=$rows51
    $Validated51.Reference=$center51
}
foreach ($tag in $models.Keys) {
    $obs=$models[$tag]
    $g=$groups[$tag.Substring(0,$tag.LastIndexOf('/'))]
    $obs.PackedEpochs=$epochs[$tag].Packed.Count
    $obs.CompleteEpochs=$epochs[$tag].Complete.Count
    # Repeated success never erases a contradictory model observation.
    # Isolate unavailable and nonmoving observations in their own counts.
    $obs.ContradictedPacked=($obs.PackedMoving -gt 0 -and ($obs.PackedMoving -lt $obs.Moving -or $obs.Conflicts))
    $obs.ContradictedComplete=($obs.Complete -gt 0 -and ($obs.Complete -lt $obs.Moving -or $obs.Conflicts))
    $obs.ConsistentPacked=($obs.PackedEpochs -ge 2 -and !$obs.ContradictedPacked)
    $obs.ConsistentComplete=($obs.CompleteEpochs -ge 2 -and !$obs.ContradictedComplete)
    if ($obs.ContradictedPacked) { $g.ContradictedPackedModels++ }
    if ($obs.ContradictedComplete) { $g.ContradictedCompleteModels++ }
    if ($obs.ConsistentPacked) { $g.ConsistentPackedModels++ }
    if ($obs.ConsistentComplete) {
        $g.ConsistentCompleteModels++
        if ($obs.CompleteCenter) { $g.ConsistentCompleteCenterModels++ }
    }
}
if ($methods.Count) {
    $methods.Values | Sort-Object Segment,Mesh,Method | Export-Csv -LiteralPath $details -NoTypeInformation
}
if ($models.Count) {
    $models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation
}
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in $groups.Values) {
    Write-Host "  $($g.Path) $($g.Mesh.Substring(0,4))    Stored positions $($g.PackedMoving)/$($g.Moving) moving    Complete streams $($g.Complete)    Consistent models $($g.ConsistentCompleteModels)"
}
Write-Host '  These comparisons use the original draw as a reference. Only verified render receipts count as skips.'
