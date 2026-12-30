param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'anchor 56'
$seg='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$seg")
$run=Join-Path $PSScriptRoot 'Anchor56.ps1'
$summary=Join-Path $out 'test60-anchor.csv'
$detail=Join-Path $out 'test60-anchor-models.csv'
$raw=Join-Path $out 'patrick-anchor56.txt'
$profile=@('Generation=60','ProfileGpu=True','CaptureMode=Diagnostic','FullRate=True','ShadowCuts=False','Rendering60=Candidate')
$profile | Set-Content "$out\active-profile.txt" -Encoding ASCII
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete,ManualEnded',"$seg,Diagnostic,Complete,True,True,True") |
    Set-Content "$out\test60-capture.csv" -Encoding ASCII
@('Event,Scene,StartQPC,Seconds,StartUTC','Start,Manual01,100,180,2026-01-01T00:00:00Z') |
    Set-Content "$out\markers.csv" -Encoding ASCII
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z','Scene=Manual01','Marked=True','RequestedSeconds=180') |
    Set-Content "$out\$seg\capture-clock.txt" -Encoding ASCII
$one='e2bfb4680f41ceec,3c62430c3db42328'
$two='674baed2c9ef9873,86077023d6c1ec62'
@('PairEvidence,SingleGroups,AuthorizesBypass','Complete session,13,False') | Set-Content "$out\test60-proof-details.csv" -Encoding ASCII
@('Mesh,Pixel,Samples,Direct,Unkeyed,Exact,PositionChanged,BothChanged,AuthorizesBypass',
    "$one,5,0,5,0,0,0,False","$two,8,0,8,0,0,0,False") | Set-Content "$out\test60-proof-pairs.csv" -Encoding ASCII
@('PredictorStatus,PredictorAdmitsDraws,Samples','Observed,False,13') | Set-Content "$out\test60-descriptors.csv" -Encoding ASCII
$proof=@('UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes')
$motion=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay,PriorEpoch,PriorInputId')
$desc=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,OtherRisk')
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Status,PriorEpoch,PriorInputId,Model,Packet,SameTopology,SameAttributes,Moving,Device,Stamp,Indices,Attributes,Axes,Clip,Projected,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,CpuPass,AffinePass,Full,Exact,Skipped')
$none='0,0000000000000000'
$empty=(('0,'*19)+'0')
$exact='1,1,1,1,1,1,1,1,0,1,8,0,0,3,0,1,1,0,1,1,0'
$full= '1,1,1,1,1,1,1,1,0,1,8,250,10000,2,0,0,0,1,1,0,0'
$clear='1,1,1,1,1,1,1,1,0,1,8,250,10000,0,0,0,0,1,1,0,0'
$miss= '1,1,1,1,1,1,1,1,0,1,8,251,10000,0,0,0,1,0,0,0,0'
$conflict='1,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0'
$start=1767225600000L
foreach ($i in 1..13) {
    $tick=if ($i -eq 5) { $start+180000 } elseif ($i -eq 11) { $start-1 } else { $start+$i-1 }
    $pair=if ($i -le 5) { $one } else { $two }
    $stride=if ($i -le 5) { 24 } else { 48 }
    $bytes=8*($stride-16)
    $id=$i.ToString('x16')
    $src="$tick,$i,$id,$pair,$stride"
    $proof+="$tick,$i,$pair,0,$id,0,$stride,4,8,$bytes,NewShape,0"
    $desc+="$src,1"
    $motion+="$src,None,First,8,0,0,0,0,0,0,0,0,0,$none"
    $state=switch ($i) {
        1 { "Learned,$none,1,1,$empty" }
        2 { "Scored,1,0000000000000001,1,$exact" }
        3 { "Scored,1,0000000000000001,1,$full" }
        4 { "Waiting,$none,0,1,$empty" }
        5 { "Scored,1,0000000000000001,1,$miss" }
        6 { "Learned,$none,2,1,$empty" }
        7 { "Scored,6,0000000000000006,2,$exact" }
        8 { "Scored,6,0000000000000006,2,$full" }
        9 { "Scored,6,0000000000000006,2,$miss" }
        10 { "Conflict,6,0000000000000006,2,$conflict" }
        11 { "Learned,$none,3,1,$empty" }
        12 { "Scored,11,000000000000000b,3,$clear" }
        13 { "NoKey,$none,0,0,$empty" }
    }
    $rows+="$src,8,4,$state"
}
$proof | Set-Content "$out\patrick-proof36.txt" -Encoding ASCII
$desc | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
$motion | Set-Content "$out\patrick-indirect55.txt" -Encoding ASCII
$rows | Set-Content $raw -Encoding ASCII
& $run -Output $out
$r=@(Import-Csv $summary)
$a=$r | Where-Object Stride -eq '24'
$b=$r | Where-Object Stride -eq '48'
$models=@(Import-Csv $detail)
if ($r.Count -ne 2 -or $models.Count -ne 3 -or $a.Joined -ne '4' -or $a.Waiting -ne '1' -or
    $a.Learned -ne '1' -or $a.Preselected -ne '2' -or $a.Linked -ne '2' -or $a.OtherRisk -ne '2' -or
    $a.CpuPass -ne '1' -or $a.AffinePass -ne '1' -or $a.Full -ne '2' -or $a.Exact -ne '1' -or
    $a.GridHits -ne '5' -or $a.FullCenter -ne '1' -or $a.RepeatedModels -ne '1' -or $a.RepeatedCoveredModels -ne '1' -or
    $b.Linked -ne '4' -or $b.MissingPrior -ne '1' -or $b.Conflict -ne '1' -or $b.Contradictions -ne '2' -or
    $b.Full -ne '2' -or $b.NoKey -ne '1' -or $b.RepeatedModels -ne '0' -or $b.Stamp -ne '3' -or
    @($r+$models | Where-Object { $_.AuthorizesReplay -ne 'False' -or $_.VerifiedRoad -ne 'False' -or $_.SavedMs -or $_.Skipped -ne '0' }).Count) {
    throw "Anchor attribution or manual boundaries incorrect $a $b"
}
# A model learned in a previous valid segment in this session is usable
# only as a reference. The previous row never increases the current total.
$earlier='Manual02-99'
[void][IO.Directory]::CreateDirectory("$out\$earlier")
@('CaptureStartUTC=2025-12-31T23:57:00Z','CaptureEndUTC=2026-01-01T00:00:00Z','Scene=Manual02','Marked=True','RequestedSeconds=180') |
    Set-Content "$out\$earlier\capture-clock.txt" -Encoding ASCII
"$earlier,Diagnostic,Complete,True,True,True" | Add-Content "$out\test60-capture.csv" -Encoding ASCII
'Start,Manual02,99,180,2025-12-31T23:57:00Z' | Add-Content "$out\markers.csv" -Encoding ASCII
& $run -Output $out
$b=Import-Csv $summary | Where-Object { $_.Segment -eq $seg -and $_.Stride -eq '48' }
if ($b.Linked -ne '5' -or $b.EarlierSegment -ne '1' -or $b.Full -ne '3' -or $b.FullWithHits -ne '2' -or $b.Learned -ne '1' -or
    $b.MissingPrior -ne '0') { throw 'Earlier-segment model did not join correctly' }

# Two matching draws in the same epoch are only one observation in time.
foreach ($file in $raw,"$out\patrick-proof36.txt","$out\patrick-descriptors39.txt","$out\patrick-indirect55.txt") {
    $copy=Get-Content -LiteralPath $file
    $copy[3]=$copy[3].Replace('1767225600002,3,','1767225600002,2,')
    $copy | Set-Content -LiteralPath $file -Encoding ASCII
}
& $run -Output $out
$a=Import-Csv $detail | Where-Object Stride -eq '24'
if ($a.Full -ne '2' -or $a.FullEpochs -ne '1' -or $a.RepeatedFull -ne 'False') { throw 'Duplicate epoch counted twice' }
$proof | Set-Content "$out\patrick-proof36.txt" -Encoding ASCII
$desc | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
$motion | Set-Content "$out\patrick-indirect55.txt" -Encoding ASCII
# CPU and affine controls do not depend on GPU readback. Missing GPU data
# must not produce either a passing result or a measured contradiction.
$copy=$rows.Clone()
$copy[2]=$copy[2].Replace($exact,'1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0')
$copy | Set-Content $raw -Encoding ASCII
& $run -Output $out
$a=Import-Csv $summary | Where-Object Stride -eq '24'
if ($a.CpuPass -ne '1' -or $a.AffinePass -ne '2' -or $a.MissingResult -ne '1' -or $a.Contradictions -ne '0' -or
    $a.Full -ne '1' -or $a.Stamp -ne '1') { throw 'Independent CPU and GPU scores were mixed' }
function Assert-RejectedAnchor56 {
    & $run -Output $out
    if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Published invalid anchor evidence' }
}
# No credit for an unverified stamp, oversize grid, failed axis, bad depth,
# foreign preselection, incorrect dimensions, a live skip, or a truncated row.
foreach ($change in '9=2','10=0000000000000006','11=2','17=0','20=1','23=251','24=10001','25=578','26=1','32=1','6=7') {
    $col,$value=$change.Split('=')
    $copy=$rows.Clone(); $f=$rows[2].Split(','); $f[[int]$col]=$value; $copy[2]=$f -join ','
    $copy | Set-Content $raw -Encoding ASCII
    Assert-RejectedAnchor56
}
@($rows+$rows[1]) | Set-Content $raw -Encoding ASCII
Assert-RejectedAnchor56
[IO.File]::WriteAllText($raw,($rows -join [char]10))
Assert-RejectedAnchor56
$rows | Set-Content $raw -Encoding ASCII
$bad=$desc.Clone(); $bad[3]=$bad[3].Replace('1767225600002,3,','1767225600002,9,')
$bad | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
Assert-RejectedAnchor56
$desc | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
$profile[2]='CaptureMode=Clean'
$profile | Set-Content "$out\active-profile.txt" -Encoding ASCII
Assert-RejectedAnchor56
Write-Host 'Verified preselected pose models, independent controls, geometry identity, capture boundaries and contradictory observations.'
