# Shared manual capture, descriptor, proof and motion checks for Targets55 and Anchor56.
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
$inv=[Globalization.CultureInfo]::InvariantCulture
$hex='\A[a-f0-9]{16}\z'
$small='\A[0-9]{1,7}\z'
$manual='\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z'

# ProofDetails already checked the native counters, byte counts, layouts and
# archive. Restrict to exactly its reconciled prefix and selected manual clock.
function Read-Window55([long]$start) {
    $receipt=@(Read-Targets55 'test56-proof-details.csv')
    if ($receipt.Count -ne 1 -or $receipt[0].PairEvidence -cnotin 'Complete session','Matched snapshot prefix' -or
        $receipt[0].AuthorizesBypass -ne 'False' -or $receipt[0].SingleGroups -cnotmatch $small) { return }
    $n=[int]$receipt[0].SingleGroups
    $path=Join-Path $Output 'patrick-proof36.txt'
    if (!$n -or $n -gt 16384 -or ![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
    $lines=[IO.File]::ReadAllLines($path)
    if ($lines.Count -le $n -or $lines.Count -gt 16385 -or $lines[0] -cne
        'UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes') { return }
    $counts=@{}; $seen=@{}; $pairs=@{}; $total=0; $exact=0; $observed=@{}; $geometry=@{}
    foreach ($r in (Read-Targets55 'test56-proof-pairs.csv')) {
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
            if ($observed.ContainsKey($id)) { $observed[$id]=$null; $geometry[$id]=$null }
            else {
                $observed[$id]=($v[0,1,5,2,3,7] -join ',')
                $geometry[$id]=($v[9,8] -join ',')
            }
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
    return @{Pairs=$pairs;Samples=$total;Exact=$exact;Indirect=$observed;Geometry=$geometry}
}

# Each comparison consumes a timestamped indirect singleton at BOTH ends.
# The descriptor report checked view counts and corresponding site records.
# A matched row says which resources were observed, never that they were safe.
function Descriptor55 {
    $receipt=@(Read-Targets55 'test56-descriptors.csv')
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

function Get-ManualStart55($cap) {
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
    return $from
}
