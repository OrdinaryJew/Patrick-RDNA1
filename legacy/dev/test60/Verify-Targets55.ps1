param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'expansion targets 55'
$seg='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$seg")
$run=Join-Path $PSScriptRoot 'Targets55.ps1'
$summary=Join-Path $out 'test60-targets.csv'
$detail=Join-Path $out 'test60-target-pairs.csv'
@('Generation=60','ProfileGpu=True','CaptureMode=Diagnostic','FullRate=True','ShadowCuts=False','Rendering60=Candidate') |
    Set-Content "$out\active-profile.txt" -Encoding ASCII
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete,ManualEnded',"$seg,Diagnostic,Complete,True,True,True") |
    Set-Content "$out\test60-capture.csv" -Encoding ASCII
@('Event,Scene,StartQPC,Seconds,StartUTC','Start,Manual01,100,180,2026-01-01T00:00:00Z') |
    Set-Content "$out\markers.csv" -Encoding ASCII
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z','Scene=Manual01','Marked=True','RequestedSeconds=180') |
    Set-Content "$out\$seg\capture-clock.txt" -Encoding ASCII
@('TimingStatus,LostMarks,CoveragePct,Frames,Windows','OK,0,95.2,2000,33') | Set-Content "$out\$seg\gpu-summary.csv" -Encoding ASCII
$pair='1111111111111111,2222222222222222'
$other='1111111111111111,3333333333333333'
$costs=@('Mesh,Pixel,Stage,TimingStatus,MeanMs,Frames,ActiveWindows,Windows',
    "$pair,compute,OK,0.45,2000,33,33","$other,compute,OK,0.04,2000,3,33","$other,raster,OK,12,2000,3,33",
    '1111111111111111,,compute,OK,0.7,2000,4,33',"$pair,raster,OK,0.5,2000,33,33")
$costs | Set-Content "$out\$seg\asset-pair-costs.csv" -Encoding ASCII
@('Segment,PreviousSegment,Comparing,RejectedRows,MismatchSamples,AtCap,Pairs,VisibleSamples,PriorShapeSameGroups,PriorBodySameGroups,AuthorizesReplay',
    "$seg,Manual01-99,True,0,0,False,1,50,30,1,False") | Set-Content "$out\test60-discovery.csv" -Encoding ASCII
@('Segment,PreviousSegment,Mesh,Pixel,VisibleSamples,PriorShapeSameGroups,PriorBodySameGroups,AuthorizesReplay',
    "$seg,Manual01-99,$pair,50,30,1,False") | Set-Content "$out\test60-discovery-pairs.csv" -Encoding ASCII
@('Mesh,Pixel,Stride,PositionOffset,BroadCandidates,RepeatedAttributes,AuthorizesReplay',
    "$pair,64,512,2,2,False","$pair,72,512,1,0,False") | Set-Content "$out\test60-road-build.csv" -Encoding ASCII
@('PairEvidence,SingleGroups,AuthorizesBypass','Complete session,10,False') | Set-Content "$out\test60-proof-details.csv" -Encoding ASCII
@('Mesh,Pixel,Samples,Direct,Unkeyed,Exact,PositionChanged,BothChanged,AuthorizesBypass',
    "$pair,10,0,10,2,6,1,False") | Set-Content "$out\test60-proof-pairs.csv" -Encoding ASCII
$proof=@('UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes')
$motion=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay,PriorEpoch,PriorInputId')
$desc=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,OtherRisk')
@('PredictorStatus,PredictorAdmitsDraws,Samples','Observed,False,10') |
    Set-Content "$out\test60-descriptors.csv" -Encoding ASCII
$zero='0,0,0,0,0,0,0,0,0'
$good='3,5,5,0,1,1,1,50,0'
$start=1767225600000L
foreach ($i in 1..10) {
    $tick=if ($i -eq 1) { $start-1 } elseif ($i -eq 10) { $start+180000 } else { $start+$i-2 }
    $id=$i.ToString('x16')
    $epoch=if ($i -eq 4) { 3 } else { $i }
    $kind=if ($i -in 1,10) { 'Exact,0' } elseif ($i -eq 2) { 'NewShape,0' } elseif ($i -eq 6) { 'BothChanged,0' } else { 'PositionChanged,384' }
    $proof+="$tick,$epoch,$pair,0,$id,0,64,6,8,384,$kind"
    $src="$tick,$epoch,$id,$pair,64"
    $desc+=if ($i -eq 8) { "$tick,999,$id,$pair,64,1" } else { "$src,1" }
    $motion+=switch ($i) {
        { $_ -in 1,2 } { "$src,None,First,8,$zero,0,0000000000000000" }
        4 { "$src,Attribute,Compared,8,3,5,5,0,0,1,0,340,0,2,0000000000000002" }
        5 { "$src,Attribute,Compared,8,$good,1,0000000000000001" }
        6 { "$src,Shape,Compared,8,$good,2,0000000000000002" }
        7 { "$src,Attribute,Compared,8,$good,6,0000000000000006" }
        9 { "$src,Attribute,Few,8,$zero,2,0000000000000002" }
        default { "$src,Attribute,Compared,8,$good,2,0000000000000002" }
    }
}
$proof | Set-Content "$out\patrick-proof36.txt" -Encoding ASCII
$desc | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
$motion | Set-Content "$out\patrick-indirect55.txt" -Encoding ASCII
& $run -Output $out
$r=@(Import-Csv $detail); $s=Import-Csv $summary
if ($r.Count -ne 3 -or $r[0].Pixel -or $r[0].SingleGroups -or $r[2].PriorBodySameGroups -or
    $r[1].ExpansionMs -ne '0.45' -or $r[1].RasterMs -ne '0.5' -or $r[1].RepeatedClassRank -ne '1' -or
    $r[1].PositionOnlyEpochs -ne '5' -or $r[1].PriorShapeSameGroups -ne '30' -or $r[1].SessionBroadLayouts -ne '2' -or
    $s.Exact -ne '0' -or $s.SingleGroups -ne '8' -or $s.SessionBroadPairs -ne '1' -or $s.RepeatedClassPairs -ne '1' -or
    $s.TimedPairs -ne '2' -or $s.MeshOnly -ne '1' -or $s.AuthorizesReplay -ne 'False' -or $s.SavedMs) {
    throw 'Invalid window selection, timing order, or shader-pair scope'
}
$a=$r[1]
if ($s.MotionJoined -ne '7' -or $s.MotionPass -ne '2' -or $s.MotionFail -ne '1' -or $a.MissingDescriptor -ne '1' -or
    $a.First -ne '1' -or $a.MissingPrior -ne '1' -or $a.ShapeOnly -ne '1' -or $a.Unsupported -ne '1' -or
    $a.AttributeLaterEpochs -ne '2' -or $a.AttributePriorEpochs -ne '2' -or $a.PassingEpochs -ne '2' -or
    $a.HeldOutVertices -ne '15' -or $a.PassWithOtherRisk -ne '2') { throw 'Invalid indirect identity or transform accounting' }
$motion[3] | Add-Content "$out\patrick-indirect55.txt" -Encoding ASCII
& $run -Output $out
$s=Import-Csv $summary
if ($s.MotionFileRead -ne 'False' -or $s.MotionPass -ne '0' -or $s.MotionUnmatched -ne '8') { throw 'Duplicate motion ID supplied evidence' }
$motion | Set-Content "$out\patrick-indirect55.txt" -Encoding ASCII
Remove-Item "$out\test60-proof-details.csv"
& $run -Output $out
$s=Import-Csv $summary
if ($s.ProofReconciled -ne 'False' -or $s.MotionPass -ne '0' -or @(Import-Csv $detail)[1].MissingProof -ne '8') { throw 'Missing proof promoted' }
$costs[1] | Add-Content "$out\$seg\asset-pair-costs.csv" -Encoding ASCII
& $run -Output $out
if ([IO.File]::Exists($summary) -or [IO.File]::Exists($detail)) { throw 'Ambiguous timing published' }
Write-Host 'Test 60 manual expansion ranking, indirect motion and evidence checks passed.'
