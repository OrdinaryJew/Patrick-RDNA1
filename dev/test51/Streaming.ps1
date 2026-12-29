# Attribute mip submission CPU time separately from Present and GPU durations.
# Diagnostic stage records are optional. Both clean arms use the same frame path.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$summary=Join-Path $Output 'test51-streaming.csv'
$eventsFile=Join-Path $Output 'test51-streaming-spikes.csv'
$phasesFile=Join-Path $Output 'test51-streaming-stages.csv'
foreach ($file in $summary,$eventsFile,$phasesFile) { [IO.File]::Delete($file) }
foreach ($key in 'active-profile.txt','markers.csv','test51-capture.csv','test51-timeline.csv','test51-timeline-health.csv') {
    $fi=[IO.FileInfo]::new((Join-Path $Output $key))
    if (!$fi.Exists -or !$fi.Length -or $fi.Length -gt 32MB) { return }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '51' -or $meta.CaptureMode -notin 'Diagnostic','Clean') { return }
$diag=$meta.CaptureMode -eq 'Diagnostic'
if ($meta.ProfileGpu -ne $diag.ToString()) { return }
$segments=@(Import-Csv -LiteralPath "$Output\test51-capture.csv")
if (!$segments.Count -or $segments.Count -gt 16) { return }
$marks=@(Import-Csv -LiteralPath "$Output\markers.csv")
$health=@(Import-Csv -LiteralPath "$Output\test51-timeline-health.csv")
$frames=@(Import-Csv -LiteralPath "$Output\test51-timeline.csv")
$raw=Join-Path $Output 'patrick-mips39.txt'
$inv=[Globalization.CultureInfo]::InvariantCulture
$sep=[char[]]@(',')
$labels='Landing','Burst','Resolve','Order','List','Record','Submit','Publish','Retire','Remake'
$header='UtcMs,Epoch,Submission,Coalesced,Ops,Textures,Buffers,Holds,TotalUs,LandingUs,BurstUs,ResolveUs,OrderUs,ListUs,RecordUs,SubmitUs,PublishUs,RetireUs,RemakeUs,Sequence,Dropped'
$results=[Collections.Generic.List[object]]::new()
$spikes=[Collections.Generic.List[object]]::new()
$phases=[Collections.Generic.List[object]]::new()
foreach ($cap in $segments) {
    $id=$cap.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,18})\z') { continue }
    $scene=$Matches[1];$tick=$Matches[2]
    if ($cap.Mode -ne $meta.CaptureMode -or $cap.Status -ne 'Complete' -or $cap.BenchmarkEligible -ne 'True' -or
        $cap.ManualEnded -ne 'True' -or $cap.ManualComplete -ne 'True' -or $cap.Rows -notmatch '^[1-9][0-9]{0,4}$' -or
        @($segments | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $h=@($health | Where-Object Segment -ceq $id)
    $mark=@($marks | Where-Object { $_.Scene -ceq $scene -and $_.StartQPC -ceq $tick })
    if ($h.Count -ne 1 -or $h[0].PresentStatus -ne 'Valid' -or $h[0].PresentIntervals -ne $cap.Rows -or
        $mark.Count -ne 2 -or $mark[0].Event -ne 'Start' -or $mark[1].Event -ne 'End' -or
        $mark[0].StartUTC -ne $mark[1].StartUTC -or $mark[0].Seconds -ne '180' -or $mark[1].Seconds -ne '180') { continue }
    try {
        $clock=Get-Content -LiteralPath "$Output\$id\capture-clock.txt" -Raw | ConvertFrom-StringData
        $start=[DateTimeOffset]::Parse($mark[0].StartUTC,$inv)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ($clock.Scene -cne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or
            [DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv) -ne $start -or ($end-$start).TotalSeconds -ne 180) { continue }
        $utc=$start.ToUnixTimeMilliseconds()
    } catch { continue }
    $drive=@($frames | Where-Object Segment -ceq $id)
    if ($drive.Count -ne [int]$cap.Rows) { continue }
    $valid=$true
    $times=[double[]]::new($drive.Count)
    $dur=[double[]]::new($drive.Count)
    for ($j=0;$j -lt $drive.Count;$j++) {
        $r=$drive[$j]
        if ($r.Ordinal -ne [string]($j+1) -or $r.OffsetMs -notmatch '^[0-9]{1,6}(\.[0-9]{1,12})?$' -or
            $r.FrameMs -notmatch '^[0-9]{1,6}(\.[0-9]{1,12})?$') { $valid=$false;break }
        $times[$j]=[double]$r.OffsetMs; $dur[$j]=[double]$r.FrameMs
        if ($dur[$j] -le 0 -or $times[$j] -gt 180000 -or $times[$j] -lt ($dur[$j]-0.05) -or
            ($j -and ($times[$j] -le $times[$j-1] -or [math]::Abs($times[$j]-$times[$j-1]-$dur[$j]) -gt 0.05))) {
            $valid=$false;break
        }
    }
    if (!$valid) { continue }

    # The generated pacing file can have over 800 columns. Only parse its
    # fixed scalar prefix. Reject bad row counts and nonmatching frame clocks.
    $pace=[IO.FileInfo]::new("$Output\$id\pacing.csv")
    $status='Missing'
    $matched=0; $late=0; $coincident=0; $slow=0
    $mipValues=[Collections.Generic.List[long]]::new()
    $local=[Collections.Generic.List[object]]::new()
    if ($pace.Exists -and $pace.Length -le 96MB) {
        $j=-1
        $status='Invalid'
        $reader39=[IO.File]::OpenText($pace.FullName)
        try {
            while ($null -ne ($line=$reader39.ReadLine())) {
                if ($j -eq -1) {
                    $cols=@{}
                    $names=$line.Split($sep,65)
                    for ($i=0;$i -lt [math]::Min(64,$names.Length);$i++) {
                        $name=$names[$i].Trim('"')
                        if ($cols.ContainsKey($name)) { $valid=$false;break }
                        $cols[$name]=$i
                    }
                    $last=0
                    foreach ($field in 'OffsetMs','PresentOrdinal','MsBetweenPresents','NativeMatch','mip_send_us_delta','mip_ops_delta','pso_build_us_delta') {
                        if (!$cols.ContainsKey($field)) { $valid=$false;break }
                        $last=[math]::Max($last,$cols[$field])
                    }
                    if (!$valid) { break }
                    $j=0
                    continue
                }
                if ($j -ge $drive.Count) { $valid=$false;break }
                $v=$line.Split($sep,($last+2))
                if ($v.Length -le $last) { $valid=$false;break }
                $offset=$v[$cols['OffsetMs']].Trim('"')
                $delta=$v[$cols['MsBetweenPresents']].Trim('"')
                $ordinal=$v[$cols['PresentOrdinal']].Trim('"')
                $native=$v[$cols['NativeMatch']].Trim('"')
                if ($offset -notmatch '^[0-9]{1,6}(\.[0-9]{1,20})?$' -or $delta -notmatch '^[0-9]{1,6}(\.[0-9]{1,20})?$' -or
                    [math]::Abs([double]$offset-$times[$j]) -gt 0.05 -or [math]::Abs([double]$delta-$dur[$j]) -gt 0.05 -or
                    $ordinal -notmatch '^[0-9]{1,18}$' -or $ordinal -cne $drive[$j].PresentOrdinal -or
                    $native -cne $drive[$j].NativeAlignment) { $valid=$false;break }
                $isLate=$dur[$j] -ge 150
                if ($isLate) { $late++ }
                $mip=$null;$ops=$null;$pso=$null
                if ($native -ceq 'Aligned') {
                    $u=$v[$cols['mip_send_us_delta']].Trim('"')
                    $n=$v[$cols['mip_ops_delta']].Trim('"')
                    $c=$v[$cols['pso_build_us_delta']].Trim('"')
                    if ($u -match '^[0-9]{1,12}$' -and $n -match '^[0-9]{1,12}$' -and $c -match '^[0-9]{1,12}$') {
                        $matched++; $mipValues.Add([long]$u)
                        $mip=[long]$u/1000.0; $ops=[long]$n; $pso=[long]$c/1000.0
                        if ($mip -ge 50) { $slow++; if ($isLate) { $coincident++ } }
                    }
                }
                if ($dur[$j] -ge 100 -or $mip -ge 5) {
                    $local.Add([pscustomobject][ordered]@{
                        Segment=$id;Mode=$cap.Mode;PresentOrdinal=$ordinal;OffsetMs=$times[$j];FrameMs=$dur[$j]
                        NativeCounters=($null -ne $mip);MipSendMs=$mip;Ops=$ops;PipelineBuildMs=$pso
                        AtLeast150ms=$isLate;MipAtLeast50ms=if ($null -ne $mip) { $mip -ge 50 };
                        MaxContainedBatchUs=$null;DominantStage=$null;DominantStageUs=$null
                        Scope='Present interval. CPU counters can overlap GPU work. Timestamp proximity does not establish a stall.'
                    })
                }
                $j++
            }
        } finally { $reader39.Dispose() }
        if ($valid -and $j -eq $drive.Count) {
            $status=if ($matched -eq $drive.Count) { 'Aligned' } else { 'Partial' }
        } else { $local.Clear(); $matched=0; $mipValues.Clear() }
    } elseif ($pace.Exists) { $status='Invalid' }
    $paced=$status -in 'Aligned','Partial'

    $sums=[long[]]::new(10);$peaks=[long[]]::new(10)
    $maxima=@{}
    $calls=0; $coalesced=0; $crossing=0; $lost=0L; $seq=0L; $total=0L; $cut=$false
    $first=$null;$final=$null
    $state=if ($diag) { 'Missing' } else { 'Disabled' }
    if ($diag -and [IO.File]::Exists($raw)) {
        $state='Malformed'
        $j=0;$valid=$true
        # Every native record ends in LF. A partial last decimal field
        # could otherwise pass width and sum checks during recovery.
        $f=[IO.File]::OpenRead($raw)
        try {
            if ($f.Length -gt 0 -and $f.Length -le 24MB) {
                $f.Position=$f.Length-1
                if ($f.ReadByte() -ne 10) { $state='Truncated' }
            }
        } finally { $f.Dispose() }
        if ($state -ne 'Truncated' -and [IO.FileInfo]::new($raw).Length -le 24MB) {
            $reader39=[IO.File]::OpenText($raw)
            try {
                while ($null -ne ($line=$reader39.ReadLine())) {
                    $j++
                    if ($j -eq 1) {
                        if ($line -cne $header) { $valid=$false; break }
                        continue
                    }
                    if ($j -gt 65537 -or $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,18},[0-9]{1,18},[01](,[0-9]{1,12}){17}\z') {
                        $valid=$false;break
                    }
                    $v=$line.Split($sep)
                    $seq=[long]$v[19]
                    if ($seq -ne $j-1 -or [long]$v[20] -lt $lost) { $valid=$false;break }
                    $lost=[long]$v[20]
                    $us=[long]$v[8]
                    $sum=0L;$best=0
                    for ($i=0;$i -lt 10;$i++) {
                        $sum+=[long]$v[9+$i]
                        if ([long]$v[9+$i] -gt [long]$v[9+$best]) { $best=$i }
                    }
                    if ($sum -ne $us -or ($v[4] -eq '0' -and $us -lt 1000)) { $valid=$false;break }
                    $at=[long]$v[0]-$utc
                    if ($at -lt 0 -or $at -ge 180000) { continue }
                    if ($at + $us/1000.0 -gt 180000) { $crossing++;continue }
                    if (!$calls -or $at -lt $first) { $first=$at }
                    if (!$calls -or $at -gt $final) { $final=$at }
                    $calls++;$total+=$us;$coalesced+=[int]$v[3]
                    for ($i=0;$i -lt 10;$i++) {
                        $part=[long]$v[9+$i]
                        $sums[$i]+=$part
                        if ($part -gt $peaks[$i]) { $peaks[$i]=$part }
                    }
                    # Wall-clock starts have millisecond precision. Require a
                    # margin on both sides. Never assign a cross-frame batch.
                    $pos=[array]::BinarySearch($times,[double]$at)
                    if ($pos -ge 0) { continue }
                    $pos=-1-$pos
                    if ($pos -ge $drive.Count -or $at-1 -lt $times[$pos]-$dur[$pos] -or
                        $at+1+$us/1000.0 -gt $times[$pos]) { continue }
                    if (!$maxima.ContainsKey($pos) -or $us -gt $maxima[$pos].Us) {
                        $maxima[$pos]=@{Us=$us;Phase=$labels[$best];Peak=[long]$v[9+$best]}
                    }
                }
            } finally { $reader39.Dispose() }
            if ($valid -and $j -gt 0) {
                $cut=$seq -ge 65536
                $state=if ($cut -or $lost) { 'Partial' } elseif (!$calls) { 'No rows in interval' } else { 'Observed' }
            }
        }
    }
    $fileOK=$state -in 'Observed','Partial','No rows in interval'
    $hasRows=$fileOK -and $calls -gt 0
    if ($hasRows) {
        for ($i=0;$i -lt 10;$i++) {
            $phases.Add([pscustomobject][ordered]@{
                Segment=$id;Status=$state;Stage=$labels[$i];Batches=$calls;TotalUs=$sums[$i]
                MeanUs=[math]::Round($sums[$i]/[double]$calls,3);PeakUs=$peaks[$i]
                Scope='Exclusive CPU wall time in logged calls. Coalesced Submit measures list close and handoff.'
            })
        }
    }
    foreach ($item in $local) {
        $idx=[array]::BinarySearch($times,[double]$item.OffsetMs)
        if ($hasRows -and $item.NativeCounters -and $maxima.ContainsKey($idx)) {
            $best=$maxima[$idx]
            $item.MaxContainedBatchUs=$best.Us
            $item.DominantStage=$best.Phase
            $item.DominantStageUs=$best.Peak
        }
        $spikes.Add($item)
    }
    $median=$null;$p99=$null;$peak=$null
    if ($matched) {
        $mipValues.Sort()
        $mid=[int][math]::Floor($matched/2.0)
        $median=($mipValues[$mid]+$mipValues[$matched-1-$mid])/2000.0
        $p99=$mipValues[[int][math]::Ceiling(0.99*$matched)-1]/1000.0
        $peak=$mipValues[$matched-1]/1000.0
    }
    $results.Add([pscustomobject][ordered]@{
        Segment=$id;Mode=$cap.Mode;PacingStatus=$status;PresentIntervals=$drive.Count;AlignedMipFrames=$matched
        FrameAtLeast150ms=if ($paced) { $late };
        MipAtLeast50ms=if ($matched) { $slow };
        Coincident150And50=if ($matched) { $coincident };
        MedianMipMs=$median;P99MipMs=$p99;PeakMipMs=$peak
        DiagnosticStatus=$state;FileRows=if ($fileOK) { $seq };FileDropped=if ($fileOK) { $lost };
        PossibleRowLimit=if ($fileOK) { $cut };BoundaryCalls=if ($fileOK) { $crossing };
        Batches=if ($fileOK) { $calls };Coalesced=if ($hasRows) { $coalesced };BatchTotalUs=if ($hasRows) { $total };
        FirstOffsetMs=if ($hasRows) { $first };LastOffsetMs=if ($hasRows) { $final };
        Scope='Frame deltas require native alignment. Diagnostic calls cover nonempty batches and slow empty calls during marker polling. No guaranteed full coverage or causal timing.'
    })
    Write-Host "Patrick Streaming    $id    Aligned mip counters $matched/$($drive.Count)    Diagnostic stages $state"
}
if ($results.Count) { $results | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8 }
if ($spikes.Count) { $spikes | Export-Csv -LiteralPath $eventsFile -NoTypeInformation -Encoding UTF8 }
if ($phases.Count) { $phases | Export-Csv -LiteralPath $phasesFile -NoTypeInformation -Encoding UTF8 }
