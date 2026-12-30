# Rank measured mesh expansion, including unsampled work. Proof36 classifies a
# single group *after* dispatch. Prior-drive first groups and session charts
# are independent leads on a shader pair, never evidence for a particular draw.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$summary=Join-Path $Output 'test55-targets.csv'
$details=Join-Path $Output 'test55-target-pairs.csv'
foreach ($path in $summary,$details) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
function Read-Targets55([string]$name) {
    $path=Join-Path $Output $name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 4MB) { Import-Csv -LiteralPath $path }
}
function Note55([string]$name) {
    $path=Join-Path $Output $name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 16KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Note55 'active-profile.txt'
if ($meta.Generation -ne '55' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.Rendering55 -cne 'Candidate' -or $meta.FullRate -ne 'True' -or $meta.ShadowCuts -ne 'False') { return }
$inv=[Globalization.CultureInfo]::InvariantCulture
$hex='\A[a-f0-9]{16}\z'
$small='\A[0-9]{1,7}\z'
$manual='\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z'

# ProofDetails already checked the native counters, byte counts, layouts and
# archive. Restrict to exactly its reconciled prefix and selected manual clock.
function Read-Window55([long]$start) {
    $receipt=@(Read-Targets55 'test55-proof-details.csv')
    if ($receipt.Count -ne 1 -or $receipt[0].PairEvidence -cnotin 'Complete session','Matched snapshot prefix' -or
        $receipt[0].AuthorizesBypass -ne 'False' -or $receipt[0].SingleGroups -cnotmatch $small) { return }
    $n=[int]$receipt[0].SingleGroups
    $path=Join-Path $Output 'patrick-proof36.txt'
    if (!$n -or $n -gt 16384 -or ![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
    $lines=[IO.File]::ReadAllLines($path)
    if ($lines.Count -le $n -or $lines.Count -gt 16385 -or $lines[0] -cne
        'UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes') { return }
    $counts=@{}; $seen=@{}; $pairs=@{}; $total=0; $exact=0; $observed=@{}
    foreach ($r in (Read-Targets55 'test55-proof-pairs.csv')) {
        $key=$r.Mesh+'/'+$r.Pixel
        if ($counts.ContainsKey($key) -or $r.AuthorizesBypass -ne 'False') { return }
        $counts[$key]=$r
        $seen[$key]=@{Samples=0;Direct=0;Unkeyed=0;Exact=0;PositionChanged=0;BothChanged=0}
    }
    for ($i=1;$i -le $n;$i++) {
        $v=$lines[$i].Split(',')
        if ($v.Count -ne 13 -or $v[0] -cnotmatch '\A[0-9]{13}\z' -or $v[1] -cnotmatch '\A[0-9]{1,20}\z' -or
            $v[2] -cnotmatch $hex -or $v[3] -cnotmatch $hex -or $v[4] -notin '0','1' -or $v[6] -notin '0','1') { return }
        $key=$v[2]+'/'+$v[3]
        $s=$seen[$key]; if (!$s) { return }
        $s.Samples++; $s.Direct+=[int]$v[4]; $s.Unkeyed+=1-[int]$v[6]
        $class=$v[11]
        if ($class -cin 'Exact','PositionChanged','BothChanged') { $s[$class]++ }
        if ([long]$v[0] -lt $start -or [long]$v[0] -ge ($start+180000)) { continue }
        if (!$pairs.ContainsKey($key)) {
            $pairs[$key]=@{Samples=0;Indirect=0;Unkeyed=0;Exact=0;PositionChanged=0;BothChanged=0
                ExactEpochs=@{};PositionEpochs=@{};BothEpochs=@{}}
        }
        $p=$pairs[$key]; $total++; $p.Samples++; $p.Indirect+=1-[int]$v[4]; $p.Unkeyed+=1-[int]$v[6]
        if ($v[4] -eq '0' -and $v[5] -ne '0000000000000000') {
            $id=$v[5]
            if ($observed.ContainsKey($id)) { $observed[$id]=$null }
            else { $observed[$id]=($v[0,1,5,2,3,7] -join ',') }
        }
        $epoch=$v[1]
        switch -CaseSensitive ($class) {
            Exact { $exact++; $p.Exact++; if ($epoch -ne '0') { $p.ExactEpochs[$epoch]=$true } }
            PositionChanged { $p.PositionChanged++; if ($epoch -ne '0') { $p.PositionEpochs[$epoch]=$true } }
            BothChanged { $p.BothChanged++; if ($epoch -ne '0') { $p.BothEpochs[$epoch]=$true } }
        }
    }
    foreach ($key in $counts.Keys) {
        foreach ($field in $seen[$key].Keys) {
            if ($counts[$key].$field -cne [string]$seen[$key][$field]) { return }
        }
    }
    return @{Pairs=$pairs;Samples=$total;Exact=$exact;Indirect=$observed}
}

# Prior drive comparison and chart capture are optional. Missing or ambiguous
# evidence stays blank. Never join a pixel-less timing to a material by mesh.
function Prior55([string]$segment) {
    $d=@(Read-Targets55 'test55-discovery.csv' | Where-Object Segment -CEQ $segment)
    if ($d.Count -ne 1 -or $d[0].Comparing -ne 'True' -or $d[0].PreviousSegment -cnotmatch $manual -or
        $d[0].PreviousSegment -ceq $segment -or $d[0].RejectedRows -ne '0' -or $d[0].MismatchSamples -ne '0' -or
        $d[0].AtCap -ne 'False' -or $d[0].AuthorizesReplay -ne 'False') { return }
    $sum=@{VisibleSamples=0;PriorShapeSameGroups=0;PriorBodySameGroups=0}; $index=@{}
    foreach ($r in (Read-Targets55 'test55-discovery-pairs.csv')) {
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
    foreach ($r in (Read-Targets55 'test55-road-build.csv')) {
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

# Each comparison consumes a timestamped indirect singleton at BOTH ends.
# The descriptor report checked view counts and corresponding site records.
# A matched row says which resources were observed, never that they were safe.
function Descriptor55 {
    $receipt=@(Read-Targets55 'test55-descriptors.csv')
    if ($receipt.Count -ne 1 -or $receipt[0].PredictorStatus -cnotin 'Observed','Capped' -or
        $receipt[0].PredictorAdmitsDraws -ne 'False') { return }
    $index=@{}
    foreach ($r in (Read-Targets55 'patrick-descriptors39.txt')) {
        if ($r.InputId -cnotmatch $hex -or $index.ContainsKey($r.InputId)) { return }
        $index[$r.InputId]=$r
    }
    if ($receipt[0].Samples -ceq [string]$index.Count) { return $index }
}
function Read-Motion55 {
    $path=Join-Path $Output 'patrick-indirect55.txt'
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 1MB) { return }
    $bytes=[IO.File]::ReadAllBytes($path)
    if (!$bytes.Length -or $bytes[-1] -ne 10) { return }
    $lines=[IO.File]::ReadAllLines($path)
    if ($lines.Count -gt 4097 -or $lines[0] -cne 'UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay,PriorEpoch,PriorInputId') { return }
    $pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[0-9a-f]{16},){3}[1-9][0-9]{1,2},(?:None|Shape|Attribute),(?:First|SameEpoch|Stationary|Few|Degenerate|Unstable|Invalid|Limited|Compared),(?:(?:0|[1-9][0-9]{0,2}),){4}(?:[01],){4}(?:0|[1-9][0-9]{0,7}),0,(?:0|[1-9][0-9]{0,19}),[0-9a-f]{16}\z'
    $index=@{}
    for ($i=1;$i -lt $lines.Count;$i++) {
        if ($lines[$i] -cnotmatch $pattern) { return }
        $f=$lines[$i].Split(',')
        $id=$f[2]; $ref=$f[6]; $state=$f[7]
        if ($id -ceq '0000000000000000' -or $index.ContainsKey($id) -or [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or
            [int]$f[5] -lt 16 -or [int]$f[5]%4 -or [int]$f[8] -gt 128 -or
            ($state -cne 'Invalid' -and ([int]$f[8] -lt 3 -or [int]$f[5] -lt 20 -or [int]$f[5] -gt 248))) { return }
        if ($state -ceq 'Compared') {
            $a=[int]$f[9]; $h=[int]$f[10]; $projected=[int]$f[11]
            if ($ref -ceq 'None' -or $a -notin 3,4 -or $h -lt 2 -or $h+$a -ne [int]$f[8] -or
                $projected -gt $h -or (!$projected -and $f[16] -ne '0') -or
                ($f[12] -eq '1' -and ($f[13] -ne '1' -or $f[14] -ne '1' -or $f[16] -ne '0')) -or
                ($f[15] -eq '1' -and ($projected -ne $h -or $f[14] -ne '1' -or [int]$f[16] -gt 250))) { return }
        } elseif (($f[9..16] -join '') -cne '00000000') { return }
        if ($ref -ceq 'None') {
            if ($state -cnotin 'First','Invalid','Limited' -or $f[18] -ne '0' -or $f[19] -ne '0000000000000000') { return }
        } elseif ($state -cin 'First','Limited' -or $f[18] -eq '0' -or $f[19] -eq '0000000000000000') { return }
        $index[$id]=$f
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
    if ($cap.Mode -cne 'Diagnostic' -or $cap.Status -cne 'Complete' -or $cap.BenchmarkEligible -ne 'True' -or
        $cap.ManualComplete -ne 'True' -or $segment -cnotmatch $manual) { return }
    $scene=$Matches[1]; $qpc=$Matches[2]
    $marker=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($marker.Count -ne 1 -or $marker[0].Seconds -ne '180' -or $cap.ManualEnded -ne 'True') { return }
    $clock=Note55 "$segment\capture-clock.txt"
    if ($clock.Scene -cne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180') { return }
    try {
        $from=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        $to=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ([DateTimeOffset]::Parse($marker[0].StartUTC,$inv) -ne $from) { return }
    } catch { return }
    if (($to-$from).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { return }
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
$captures=@(Read-Targets55 'test55-capture.csv')
if ($captures.Count -gt 24) { return }
foreach ($cap in $captures) {
    if (@($captures | Where-Object Segment -CEQ $cap.Segment).Count -eq 1) { Rank55 $cap }
}
if ($totals.Count) {
    $rows | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8
    $totals | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
}
