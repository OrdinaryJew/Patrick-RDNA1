# Rank measured mesh expansion, including unsampled work. Proof36 classifies a
# single group *after* dispatch. Prior-drive first groups and session charts
# are independent leads on a shader pair, never evidence for a particular draw.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$summary=Join-Path $Output 'test61-targets.csv'
$details=Join-Path $Output 'test61-target-pairs.csv'
foreach ($path in $summary,$details) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
. "$PSScriptRoot\Evidence55.ps1"
$meta=Note55 'active-profile.txt'
if ($meta.Generation -ne '61' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.Rendering61 -cne 'Candidate' -or $meta.FullRate -ne 'True' -or $meta.ShadowCuts -ne 'False') { return }
# Prior drive comparison and chart capture are optional. Missing or ambiguous
# evidence stays blank. Never join a pixel-less timing to a material by mesh.
function Prior55([string]$segment) {
    $d=@(Read-Targets55 'test61-discovery.csv' | Where-Object Segment -CEQ $segment)
    if ($d.Count -ne 1 -or $d[0].Comparing -ne 'True' -or $d[0].PreviousSegment -cnotmatch $manual -or
        $d[0].PreviousSegment -ceq $segment -or $d[0].RejectedRows -ne '0' -or $d[0].MismatchSamples -ne '0' -or
        $d[0].AtCap -ne 'False' -or $d[0].AuthorizesReplay -ne 'False') { return }
    $sum=@{VisibleSamples=0;PriorShapeSameGroups=0;PriorBodySameGroups=0}; $index=@{}
    foreach ($r in (Read-Targets55 'test61-discovery-pairs.csv')) {
        if ($r.Segment -cne $segment) { continue }
        $key=$r.Mesh+'/'+$r.Pixel
        if ($index.ContainsKey($key) -or $r.Mesh -cnotmatch $hex -or $r.Pixel -cnotmatch $hex -or
            $r.PreviousSegment -cne $d[0].PreviousSegment -or $r.AuthorizesReplay -ne 'False') { return }
        foreach ($f in $sum.Keys) { if ($r.$f -cnotmatch $small) { return } }
        if ([int]$r.PriorShapeSameGroups -gt [int]$r.VisibleSamples -or
            [int]$r.PriorBodySameGroups -gt [int]$r.PriorShapeSameGroups) { return }
        $sum.VisibleSamples+=[int]$r.VisibleSamples
        $sum.PriorShapeSameGroups+=[int]$r.PriorShapeSameGroups
        $sum.PriorBodySameGroups+=[int]$r.PriorBodySameGroups
        $index[$key]=$r
    }
    foreach ($f in $sum.Keys) { if ($d[0].$f -cne [string]$sum[$f]) { return } }
    if ($d[0].Pairs -ceq [string]$index.Count) { return $index }
}
function Charts55 {
    $layouts=@{}; $index=@{}
    foreach ($r in (Read-Targets55 'test61-road-build.csv')) {
        $key=$r.Mesh+'/'+$r.Pixel
        $layout=$key+'/'+$r.Stride+'/'+$r.PositionOffset
        if ($r.Mesh -cnotmatch $hex -or $r.Pixel -cnotmatch $hex -or $layouts.ContainsKey($layout) -or
            $r.Stride -cnotmatch $small -or $r.PositionOffset -cnotmatch $small -or $r.AuthorizesReplay -ne 'False' -or
            $r.BroadCandidates -cnotmatch $small -or $r.RepeatedAttributes -cnotmatch $small) { return }
        $layouts[$layout]=$true
        if (!$index.ContainsKey($key)) { $index[$key]=@{Broad=0;Repeated=0} }
        if ([int]$r.BroadCandidates) { $index[$key].Broad++ }
        if ([int]$r.RepeatedAttributes) { $index[$key].Repeated++ }
    }
    return $index
}

function Study55($proof,[long]$start) {
    $study=@{}
    if (!$motion) { return $study }
    $bound=@{}
    foreach ($id in $motion.Keys) {
        $f=$motion[$id]; $key=$f[3]+'/'+$f[4]
        if ([long]$f[0] -lt $start -or [long]$f[0] -ge ($start+180000)) { continue }
        if (!$study.ContainsKey($key)) {
            $study[$key]=@{Joined=0;First=0;Shape=0;Unsupported=0;MissingPrior=0;Stationary=0;MissingProof=0;MissingDescriptor=0
                Prior=@{};Later=@{};Passed=0;Failed=0;PassEpochs=@{};HeldOut=0;PassWithOtherRisk=0}
        }
        $m=$study[$key]
        if (($f[0..5] -join ',') -cne $proof.Indirect[$id]) { $m.MissingProof++; continue }
        $d=$null
        if ($descriptors) { $d=$descriptors[$id] }
        if (!$d -or ($d.UtcMs,$d.Epoch,$d.InputId,$d.Mesh,$d.Pixel,$d.Stride -join ',') -cne $proof.Indirect[$id]) {
            $m.MissingDescriptor++; continue
        }
        $bound[$id]=$f
    }
    foreach ($id in $bound.Keys) {
        $f=$bound[$id]; $key=$f[3]+'/'+$f[4]
        $m=$study[$key]; $m.Joined++
        if ($f[7] -ceq 'First') { $m.First++; continue }
        if ($f[6] -ceq 'Shape') { $m.Shape++; continue }
        if ($f[6] -cne 'Attribute' -or $f[7] -cnotin 'Compared','Stationary') { $m.Unsupported++; continue }
        $base=$bound[$f[19]]
        if (!$base -or $base[1] -cne $f[18] -or [decimal]$base[1] -ge [decimal]$f[1] -or
            [long]$base[0] -gt [long]$f[0] -or ($base[3..5] -join ',') -cne ($f[3..5] -join ',') -or
            $base[8] -cne $f[8] -or ($base[7] -cne 'First' -and $base[6] -cne 'Shape')) {
            $m.MissingPrior++; continue
        }
        $m.Prior[$base[1]]=$true; $m.Later[$f[1]]=$true
        if ($f[7] -ceq 'Stationary') { $m.Stationary++; continue }
        $m.HeldOut+=[int]$f[10]
        if ($f[13] -eq '1' -and $f[15] -eq '1') {
            $m.Passed++; $m.PassEpochs[$f[1]]=$true
            if ($descriptors[$id].OtherRisk -ne '0' -or $descriptors[$base[2]].OtherRisk -ne '0') { $m.PassWithOtherRisk++ }
        } else { $m.Failed++ }
    }
    return $study
}

function Rank55($cap) {
    $segment=$cap.Segment
    $from=Get-ManualStart55 $cap
    if ($null -eq $from) { return }
    $gpu=@(Read-Targets55 "$segment\gpu-summary.csv")
    if ($gpu.Count -ne 1 -or $gpu[0].TimingStatus -cne 'OK' -or $gpu[0].LostMarks -ne '0' -or
        $gpu[0].CoveragePct -cnotmatch '\A[0-9]{1,3}(?:\.[0-9]+)?\z' -or [double]$gpu[0].CoveragePct -lt 90 -or
        [double]$gpu[0].CoveragePct -gt 100 -or $gpu[0].Frames -cnotmatch '\A[1-9][0-9]{0,6}\z' -or
        $gpu[0].Windows -cnotmatch '\A[1-9][0-9]{0,6}\z') { return }
    $stages=@{compute=@{};raster=@{}}
    foreach ($r in (Read-Targets55 "$segment\asset-pair-costs.csv")) {
        if ($r.Mesh -cnotmatch $hex -or ($r.Pixel -and $r.Pixel -cnotmatch $hex) -or
            $r.Stage -cnotin 'compute','raster' -or $r.TimingStatus -cne 'OK' -or $r.Frames -cne $gpu[0].Frames -or
            $r.Windows -cne $gpu[0].Windows -or $r.ActiveWindows -cnotmatch $small -or
            [int]$r.ActiveWindows -gt [int]$r.Windows -or
            $r.MeanMs -cnotmatch '\A[0-9]{1,6}(?:\.[0-9]{1,12})?(?:[eE][+-]?[0-9]{1,2})?\z') { return }
        $key=$r.Mesh+'/'+$r.Pixel
        if ($stages[$r.Stage].ContainsKey($key)) { return }
        $stages[$r.Stage][$key]=$r
    }
    if (!$stages.compute.Count) { return }
    $start=$from.ToUnixTimeMilliseconds()
    $proof=Read-Window55 $start
    $verified=$null -ne $proof
    if (!$verified) { $proof=@{Pairs=@{};Indirect=@{}} }
    $prior=Prior55 $segment
    $study=Study55 $proof $start
    $joined=0; $passed=0; $failed=0; $indirect=0
    $rank=0; $targets=0; $broad=0; $explicit=0
    $pairMs=0.0; $otherMs=0.0; $targetMs=0.0; $broadMs=0.0
    $ordered=$stages.compute.Values | Sort-Object @{Expression={[double]$_.MeanMs};Descending=$true},Mesh,Pixel
    foreach ($r in $ordered) {
        $key=$r.Mesh+'/'+$r.Pixel
        $rank++; $p=$proof.Pairs[$key]; $prev=$null; $chart=$null
        if ($prior) { $prev=$prior[$key] }
        if ($charts) { $chart=$charts[$key] }
        $m=$study[$key]
        $joined+=[int]$m.Joined; $passed+=[int]$m.Passed; $failed+=[int]$m.Failed; $indirect+=[int]$p.Indirect
        $ms=[double]$r.MeanMs
        if ($r.Pixel) { $explicit++; $pairMs+=$ms } else { $otherMs+=$ms }
        $lead=if (!$r.Pixel) { 'No pixel identifier' }
            elseif ($p -and $p.ExactEpochs.Count -ge 2) { 'Repeated exact output class' }
            elseif ($p -and $p.PositionEpochs.Count -ge 2) { 'Repeated position-only change' }
            elseif ($p -and $p.Exact) { 'Isolated exact output' }
            elseif ($prev -and [int]$prev.PriorShapeSameGroups) { 'Prior shape' }
            elseif ($p) { 'Other single-group observations' } else { 'No single-group observation' }
        $priority=$lead.StartsWith('Repeated')
        if ($priority) { $targets++; $targetMs+=$ms }
        if ($chart -and $chart.Broad) { $broad++; $broadMs+=$ms }
        $rows.Add([pscustomobject][ordered]@{
            Segment=$segment;ExpansionRank=$rank;Mesh=$r.Mesh;Pixel=$r.Pixel;ExpansionMs=$r.MeanMs
            RasterMs=$stages.raster[$key].MeanMs;ActiveWindows=$r.ActiveWindows;Lead=$lead
            RepeatedClassRank=$(if ($priority) { $targets })
            SingleGroups=$p.Samples;Indirect=$p.Indirect;Unkeyed=$p.Unkeyed
            Exact=$p.Exact;PositionOnly=$p.PositionChanged;BothChanged=$p.BothChanged
            ExactEpochs=$(if ($p) { $p.ExactEpochs.Count });PositionOnlyEpochs=$(if ($p) { $p.PositionEpochs.Count })
            BothChangedEpochs=$(if ($p) { $p.BothEpochs.Count })
            MotionJoined=[int]$m.Joined;MotionUnmatched=$(if ($verified) { [int]$p.Indirect-[int]$m.Joined })
            MissingProof=[int]$m.MissingProof;MissingDescriptor=[int]$m.MissingDescriptor
            First=[int]$m.First;ShapeOnly=[int]$m.Shape;Unsupported=[int]$m.Unsupported
            MissingPrior=[int]$m.MissingPrior;Stationary=[int]$m.Stationary
            AttributePriorEpochs=[int]$m.Prior.Count;AttributeLaterEpochs=[int]$m.Later.Count
            HeldOutVertices=[int]$m.HeldOut;MotionPass=[int]$m.Passed;MotionFail=[int]$m.Failed
            PassingEpochs=[int]$m.PassEpochs.Count;PassWithOtherRisk=[int]$m.PassWithOtherRisk
            PreviousSegment=$prev.PreviousSegment;FirstGroups=$prev.VisibleSamples
            PriorShapeSameGroups=$prev.PriorShapeSameGroups;PriorBodySameGroups=$prev.PriorBodySameGroups
            SessionBroadLayouts=$chart.Broad;SessionRepeatedAttributeLayouts=$chart.Repeated
            AuthorizesReplay=$false;VerifiedRoad=$false;SavedMs=''
        })
    }
    $totals.Add([pscustomobject][ordered]@{
        Segment=$segment;Frames=$gpu[0].Frames;Windows=$gpu[0].Windows;CoveragePct=$gpu[0].CoveragePct
        SingleGroups=$proof.Samples;Exact=$proof.Exact;TimedPairs=$explicit;MeshOnly=$rank-$explicit
        PairExpansionMs=[math]::Round($pairMs,6);MeshOnlyExpansionMs=[math]::Round($otherMs,6)
        RepeatedClassPairs=$targets;RepeatedClassPairExpansionMs=[math]::Round($targetMs,6)
        ProofReconciled=$verified;TimedIndirect=$(if ($verified) { $indirect });MotionJoined=$joined
        MotionUnmatched=$(if ($verified) { $indirect-$joined })
        MotionPass=$passed;MotionFail=$failed;MotionFileRead=($null -ne $motion);DescriptorFileRead=($null -ne $descriptors)
        SessionBroadPairs=$broad;SessionBroadPairExpansionMs=[math]::Round($broadMs,6)
        Scope='Whole-pair costs. Categories can overlap. Repeated classes require distinct positive epochs, possibly different objects. Session broad layouts are before occlusion.'
        AuthorizesReplay=$false;VerifiedRoad=$false;SavedMs=''
    })
}
$motion=Read-Motion55
$descriptors=Descriptor55
$charts=Charts55
$rows=[Collections.Generic.List[object]]::new()
$totals=[Collections.Generic.List[object]]::new()
$markers=@(Read-Targets55 'markers.csv')
$captures=@(Read-Targets55 'test61-capture.csv')
if ($captures.Count -gt 24) { return }
foreach ($cap in $captures) {
    if (@($captures | Where-Object Segment -CEQ $cap.Segment).Count -eq 1) { Rank55 $cap }
}
if ($totals.Count) {
    $rows | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8
    $totals | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
}
