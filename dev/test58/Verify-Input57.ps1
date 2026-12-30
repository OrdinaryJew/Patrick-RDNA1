param([Parameter(Mandatory)][string]$Root,[switch]$FootprintSeed57)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'input 57'
if ($FootprintSeed57) { $out=Join-Path $Root 'footprint 57' }
$seg='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$seg")
$run=Join-Path $PSScriptRoot 'Input57.ps1'
$summary=Join-Path $out 'test58-input-audit.csv'
$detail=Join-Path $out 'test58-input-models.csv'
$raw=Join-Path $out 'patrick-input57.txt'
$profile=@('Generation=58','ProfileGpu=True','CaptureMode=Diagnostic','FullRate=True','ShadowCuts=False','Rendering58=Candidate')
$profile | Set-Content "$out\active-profile.txt" -Encoding ASCII
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete,ManualEnded',"$seg,Diagnostic,Complete,True,True,True") |
    Set-Content "$out\test58-capture.csv" -Encoding ASCII
@('Event,Scene,StartQPC,Seconds,StartUTC','Start,Manual01,100,180,2026-01-01T00:00:00Z') |
    Set-Content "$out\markers.csv" -Encoding ASCII
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z','Scene=Manual01','Marked=True','RequestedSeconds=180') |
    Set-Content "$out\$seg\capture-clock.txt" -Encoding ASCII
$pair='e2bfb4680f41ceec,3c62430c3db42328'
@('PairEvidence,SingleGroups,AuthorizesBypass','Complete session,5,False') | Set-Content "$out\test58-proof-details.csv" -Encoding ASCII
@('Mesh,Pixel,Samples,Direct,Unkeyed,Exact,PositionChanged,BothChanged,AuthorizesBypass',
    "$pair,5,0,5,0,0,0,False") | Set-Content "$out\test58-proof-pairs.csv" -Encoding ASCII
@('PredictorStatus,PredictorAdmitsDraws,Samples','Observed,False,5') | Set-Content "$out\test58-descriptors.csv" -Encoding ASCII
$proof=@('UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes')
$motion=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay,PriorEpoch,PriorInputId')
$desc=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,OtherRisk,MissingViews,OtherTables,ConstantsKnown,RootViews,GpuViews')
$anchors=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Triangles,Status,PriorEpoch,PriorInputId,Model,Packet,SameTopology,SameAttributes,Moving,Device,Stamp,Indices,Attributes,Axes,Clip,Projected,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,CpuPass,AffinePass,Full,Exact,Skipped')
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Frozen,HeapTraversal,Promotions,WritesOrReplacement,TableRisk,OtherUserData,PlanRisk,ResidualRisk,Root3,Piece16,Hint,Constants,PassKnown,Prior,PassMatches,PriorConstants,ConstantsMatch,Filter,PassConfirmed,Pose,ObjectScheduled,ObjectRead,ObjectAgrees,SeedPose,BasisChanged,OriginChanged,RowTrial,RowPass,ColumnTrial,ColumnPass,Skipped')
$none='0,0000000000000000'
$prior='1,0000000000000001'
$empty=('0,'*19)+'0'
$full='1,1,1,1,1,1,1,1,0,1,8,250,10000,2,0,0,1,1,1,0,0'
$miss='1,1,1,1,1,1,1,1,0,1,8,251,10000,0,0,0,0,0,0,0,0'
$conflict='1,1,1,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0'
foreach ($i in 1..5) {
    $tick=1767225600000L+$i
    $id=$i.ToString('x16')
    $src="$tick,$i,$id,$pair,24"
    $proof+="$tick,$i,$pair,0,$id,0,24,4,8,64,NewShape,0"
    $desc+="$src,1,0,0,1,1,1"
    $motion+="$src,None,First,8,0,0,0,0,0,0,0,0,0,$none"
    $state=switch ($i) {
        1 { "Learned,$none,1,1,$empty" }
        2 { "Scored,$prior,1,$full" }
        3 { "Scored,$prior,1,$miss" }
        4 { "Scored,$prior,1,$miss" }
        5 { "Conflict,$prior,1,$conflict" }
    }
    if ($FootprintSeed57 -and $i -gt 1) { $state="Scored,$prior,1,$full" }
    $anchors+="$src,8,4,$state"
    $bits=[int[]]::new(37)
    foreach ($k in 6,7,12,13,14,15,16,17,18,24,25,26,27,28) { $bits[$k]=1 }
    if ($i -gt 1) { foreach ($k in 19,20,21,22,23,29) { $bits[$k]=1 } }
    if ($i -eq 3) { foreach ($k in 30,32,33,34) { $bits[$k]=1 } }
    if ($i -eq 4) { $bits[22]=0; $bits[23]=0; $bits[28]=0 }
    if ($i -eq 5) { $bits[20]=0; $bits[23]=0 }
    $rows+="$src,"+($bits[6..36] -join ',')
}
$proof | Set-Content "$out\patrick-proof36.txt" -Encoding ASCII
$desc | Set-Content "$out\patrick-descriptors39.txt" -Encoding ASCII
$motion | Set-Content "$out\patrick-indirect55.txt" -Encoding ASCII
$anchors | Set-Content "$out\patrick-anchor56.txt" -Encoding ASCII
$rows | Set-Content $raw -Encoding ASCII
if ($FootprintSeed57) { return }
& "$PSScriptRoot\Anchor56.ps1" -Output $out
& $run -Output $out
$r=Import-Csv $summary
$m=Import-Csv $detail
if ($r.Joined -ne '5' -or $r.PairRisk -ne '4' -or $r.Linked -ne '4' -or $r.FilteredLinks -ne '2' -or
    $r.FilterFull -ne '1' -or $r.FilterMiss -ne '1' -or $r.ExcludedMiss -ne '1' -or $r.ExcludedConflict -ne '1' -or
    $m.Model -ne '1' -or $m.RowRecovered -ne '1' -or $m.ColumnRecovered -ne '0' -or $m.BothObjectCopies -ne '3' -or
    $m.ObjectMismatch -ne '1' -or $m.AuthorizesReplay -ne 'False' -or $m.VerifiedRoad -ne 'False' -or $m.SavedMs -or
    !(Test-Path "$out\test58-anchor.csv")) { throw 'Input filter, risk, pose accounting or retained anchor report failed' }
$rows[0,2,3,4,5] | Set-Content $raw -Encoding ASCII
& $run -Output $out
$r=Import-Csv $summary
if ($r.Missing -ne '1' -or $r.MissingSeed -ne '4' -or $r.FilteredLinks -ne '0') { throw 'Missing seed became filter evidence' }
function Assert-RejectedInput57 {
    & $run -Output $out
    if ((Test-Path $summary) -or (Test-Path $detail)) { throw 'Contradictory input evidence accepted' }
}
foreach ($change in '1=7','6=0','12=0','15=0','18=0','19=0','21=0','22=0','23=0','27=0','30=0','32=0','36=1') {
    $bad=$rows.Clone(); $f=$bad[3].Split(',')
    $index,$v=$change.Split('='); $f[[int]$index]=$v
    $bad[3]=$f -join ','
    $bad | Set-Content $raw -Encoding ASCII
    Assert-RejectedInput57
}
($rows+$rows[2]) | Set-Content $raw -Encoding ASCII
Assert-RejectedInput57
$rows | Set-Content $raw -Encoding ASCII
$profile[2]='CaptureMode=Clean'
$profile | Set-Content "$out\active-profile.txt" -Encoding ASCII
Assert-RejectedInput57
Write-Host 'Verified pass and constant checks, object agreement, alternate pose trials, conflicts and missing input records.'
