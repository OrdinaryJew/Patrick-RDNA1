# Hinted bank receipts are a subset of the ordinary replay stream. Only the
# separate StoredSkip receipts count as avoided expansion. All source masks
# stay diagnostic, even if the same output words never change on this drive.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test51-residency.csv'
$lanes=Join-Path $Output 'test51-lanes.csv'
$histogram=Join-Path $Output 'test51-lane-histogram.csv'
foreach ($p in $dest,$lanes,$histogram) { [IO.File]::Delete($p) }
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile) -or [IO.FileInfo]::new($profile).Length -gt 64KB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '51' -or $meta.Rendering51 -cnotin 'Candidate','Control' -or
    $meta.CaptureMode -cnotin 'Clean','Diagnostic') { return }

# Reuse only windows accepted by ReplayDetails. A session row always means
# every sampled command, including loading. Never add it to a manual window.
$windows=[ordered]@{Session=0L}
$replay=@{}
$details=Join-Path $Output 'test51-replay-details.csv'
if ([IO.File]::Exists($details) -and [IO.FileInfo]::new($details).Length -lt 256KB) {
    foreach ($r in Import-Csv -LiteralPath $details) {
        if ($r.Arm -cne $meta.Rendering51 -or $r.Capture -cne $meta.CaptureMode -or
            $r.CompleteLog -ne 'True' -or $r.SessionInvalid -ne '0' -or $r.UnexpectedSessionRows -ne '0') { continue }
        $id=$r.Segment
        if ($id -ceq 'Session') { $replay[$id]=$r; continue }
        if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $windows.Count -gt 16) { continue }
        $clock=Join-Path $Output "$id\capture-clock.txt"
        if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) { continue }
        try {
            $times=Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
            $when=[DateTimeOffset]::Parse($times.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
            $windows[$id]=$when.ToUnixTimeMilliseconds()
            $replay[$id]=$r
        } catch { continue }
    }
}
$bank=Join-Path $Output 'patrick-residency40.txt'
$hot=Join-Path $Output 'patrick-hot-hits40.txt'
function Read-Bank40 {
    if (![IO.File]::Exists($bank) -or [IO.FileInfo]::new($bank).Length -gt 512) { return }
    $data=[IO.File]::ReadAllText($bank)
    if ($data -cnotmatch '\AHistoryRows,ExactHints,AttributeHints,HotRows,HotResident,AllResident,HotBytes,HistoryValid\r?\n((?:[0-9]{1,8},){7}[01])\r?\n\z') { return }
    $v=[int[]]($Matches[1].Split(','))
    if ($v[0] -gt 65536 -or $v[0] -ne ($v[1]+$v[2]) -or $v[3] -gt $v[0] -or $v[4] -gt $v[3] -or
        $v[4] -gt $v[5] -or $v[5] -gt 2048 -or $v[6] -gt 24MB -or $v[6] -lt (3840*$v[4]) -or
        $v[6] -gt (33024*$v[4]) -or (!$v[7] -and $v[0])) { return }
    return ,$v
}
$state=Read-Bank40
$counts=@{}
foreach ($name in $windows.Keys) { $counts[$name]=@{Attributes=0;Full=0;StoredSkip=0;Pairs=@{}} }
function Open-Study40([string]$File,[string]$Header,[long]$Limit) {
    $stream=[IO.File]::OpenRead($File)
    try {
        if (!$stream.Length -or $stream.Length -gt $Limit) { throw 'Unexpected length' }
        $stream.Position=$stream.Length-1
        if ($stream.ReadByte() -ne 10) { throw 'Truncated row' }
        $stream.Position=0
        $reader=[IO.StreamReader]::new($stream)
        if ($reader.ReadLine() -cne $Header) { throw 'Invalid header' }
        return $reader
    } catch { $stream.Dispose(); throw }
}
function Read-Hits40 {
    if (!$state) { return 'Missing or invalid inventory' }
    if (!$state[7]) { return 'Rejected history' }
    if (![IO.File]::Exists($hot)) { return 'Missing receipts' }
    $reader=Open-Study40 $hot 'UtcMs,Mesh,Pixel,Kind,Indices' 32MB
    try {
        $n=0
        while ($null -ne ($line=$reader.ReadLine())) {
            $n++
            if ($n -ge 360000) { return 'Capped receipts' }
            if (!$state[4] -or $line.Length -gt 96 -or
                $line -cnotmatch '\A([1-9][0-9]{12}),([0-9a-f]{16},[0-9a-f]{16}),(Attributes|Full|StoredSkip),([1-9][0-9]{0,2})\z') { return 'Invalid receipt' }
            $at=[long]$Matches[1]; $pair=$Matches[2]; $kind=$Matches[3]; $indices=[int]$Matches[4]
            if ($indices -gt 384 -or $indices%3) { return 'Invalid triangle count' }
            foreach ($name in $windows.Keys) {
                $dt=$at-$windows[$name]
                if ($name -ceq 'Session' -or ($dt -ge 0 -and $dt -lt 180000)) {
                    $counts[$name][$kind]++
                    if ($kind -ceq 'StoredSkip') { $counts[$name].Pairs[$pair]++ }
                }
            }
        }
        if (!$state[0]) { return 'Learning' }
        if (!$state[4]) { return 'No hinted rows resident' }
        return 'Observed'
    } finally { $reader.Dispose() }
}
try { $status=Read-Hits40 } catch { $status='Malformed receipts' }
# FullCommands includes completed post-expansion matches. A hinted early
# command must also be present in the admitted gate counts for the same
# window and shader pair. A payload audit alone cannot support that claim.
$admitted=@{}
if ($status -eq 'Observed' -and $counts.Session.StoredSkip) {
    try {
        foreach ($file in 'test51-gates.csv','test51-gate-pairs.csv') {
            $path=Join-Path $Output $file
            if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64MB) { continue }
            foreach ($gate in Import-Csv -LiteralPath $path) {
                if ($gate.Arm -cne $meta.Rendering51 -or $gate.Capture -cne $meta.CaptureMode -or
                    $gate.StoredSkipObserved -ne 'True' -or $gate.StoredCommandSkips -cnotmatch '\A[1-9][0-9]{0,5}\z' -or
                    $gate.ResidentRows -ne [string]$state[5]) { continue }
                $k=$gate.Segment
                if ($file -eq 'test51-gate-pairs.csv') { $k+=','+$gate.Mesh+','+$gate.Pixel }
                if ($admitted.ContainsKey($k)) { $admitted[$k]=0 }
                else { $admitted[$k]=[int]$gate.StoredCommandSkips }
            }
        }
    } catch { $admitted.Clear() }
}
$report=foreach ($id in $windows.Keys) {
    $c=$counts[$id]; $r=$replay[$id]
    $ok=$status -in 'Observed','Learning','No hinted rows resident'
    $label=$status
    if ($ok -and !$r) { $ok=$false; $label='No complete replay witness' }
    if ($ok -and (($c.Full+$c.StoredSkip) -gt [int]$r.FullCommands -or $c.Attributes -gt [int]$r.AttributeCommands)) {
        $ok=$false; $label='Inconsistent command counts'
    }
    if ($ok -and $c.StoredSkip) {
        $confirmed=$c.StoredSkip -le [int]$admitted[$id]
        foreach ($pair in $c.Pairs.Keys) {
            if ($c.Pairs[$pair] -gt [int]$admitted["$id,$pair"]) { $confirmed=$false; break }
        }
        if (!$confirmed) { $ok=$false; $label='Unconfirmed stored skip' }
    }
    $out=[ordered]@{Segment=$id;Arm=$meta.Rendering51;Capture=$meta.CaptureMode;Status=$label}
    $names='HistoryRows','ExactHints','AttributeHints','HotRows','HotResident','AllResident','HotBytes','HistoryValid'
    for ($i=0;$i -lt 8;$i++) { $out[$names[$i]]=if ($state) { $state[$i] } }
    $out.HotAttributes=if ($ok) { $c.Attributes }
    $out.HotFullAfterExpansion=if ($ok) { $c.Full }
    $out.HotStoredSkips=if ($ok) { $c.StoredSkip }
    $out.ReplayCommands=if ($ok) { [int]$r.FullCommands+[int]$r.AttributeCommands }
    [pscustomobject]$out
}
$report | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
if ($meta.Rendering51 -cne 'Candidate' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
$raw=Join-Path $Output 'patrick-lanes40.txt'
if (![IO.File]::Exists($raw)) { return }
# Columns start immediately after the 16-byte clip position. A bit must
# agree for EVERY referenced vertex. Varied further excludes constants.
# A missing descriptor or different acquisition method is never a match.
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Kind,ReferenceEpoch,Prediction,SameTopology,LiveVertices,EqualMask,VariedMask,ChangedMask,ComparedSites,ChangedSites,OtherRisk'
$groups=@{}; $seen=@{}
function Read-Lanes40 {
    $reader=Open-Study40 $raw $header 12MB
    try {
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($seen.Count -ge 32768 -or $line.Length -gt 330 -or
                $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,20},(?:[0-9a-f]{16},){3}[1-9][0-9]{1,2},(Static|All),[0-9]{1,20},(ChangedShape|ChangedAttributes|FreshPositions|Exact),[01],[1-9][0-9]{0,2},(?:[0-9]{1,20},){5}[01]\z') { throw 'Invalid lane row' }
            $f=$line.Split(',')
            $id=$f[2]+$f[6]
            if ($seen.ContainsKey($id) -or $f[2] -eq '0000000000000000' -or [uint64]$f[1] -le [uint64]$f[7]) { throw 'Repeated or unpaired input' }
            $seen[$id]=$true
            $stride=[int]$f[5]; $n=[int]$f[10]; $same=[int]$f[9]
            if ($stride -lt 20 -or $stride -gt 248 -or $stride%4 -or $n -gt 128 -or
                (($same -eq 0) -ne ($f[8] -ceq 'ChangedShape'))) { throw 'Invalid shape' }
            $width=[int](($stride-16)/4)
            $all=([uint64]1 -shl $width)-1
            $equal=[uint64]$f[11]; $varied=[uint64]$f[12]; $changed=[uint64]$f[13]
            $sites=[uint64]$f[14]; $rebound=[uint64]$f[15]
            if (($equal -band $varied) -ne $varied -or ($equal -band $changed) -or
                (($equal -bor $changed) -ne $(if ($same) { $all } else { 0 })) -or
                (($changed -ne 0) -ne ($f[8] -ceq 'ChangedAttributes')) -or
                ($sites -band $rebound) -ne $rebound) { throw 'Contradictory lane masks' }
            $key=$f[3]+','+$f[4]+','+$f[5]+','+$f[6]
            if (!$groups.ContainsKey($key)) {
                if ($groups.Count -ge 4096) { throw 'Too many source groups' }
                $groups[$key]=@{Compared=0;Same=0;Risk=0;Equal=[int[]]::new($width);Varied=[int[]]::new($width)
                    Sites=[int[]]::new(64);Changed=[int[]]::new(64)}
            }
            $g=$groups[$key]
            $g.Compared++; $g.Same+=$same; $g.Risk+=[int]$f[16]
            for ($j=0;$j -lt 64;$j++) {
                $bit=[uint64]1 -shl $j
                if ($sites -band $bit) { $g.Sites[$j]++ }
                if ($rebound -band $bit) { $g.Changed[$j]++ }
                if ($j -ge $width) { continue }
                if ($equal -band $bit) { $g.Equal[$j]++ }
                if ($varied -band $bit) { $g.Varied[$j]++ }
            }
        }
    } finally { $reader.Dispose() }
}
try { Read-Lanes40 } catch { Write-Warning "Invalid source comparison log. $($_.Exception.Message)"; return }
if (!$seen.Count) { return }
$summary=[Collections.Generic.List[object]]::new()
$details40=foreach ($key in ($groups.Keys | Sort-Object)) {
    $f=$key.Split(','); $g=$groups[$key]
    $stable=0; $useful=0
    if ($g.Same) {
        for ($i=0;$i -lt $g.Equal.Length;$i++) {
            if ($g.Equal[$i] -eq $g.Same) {
                $stable++
                if ($g.Varied[$i] -eq $g.Same) { $useful++ }
            }
            [pscustomobject]@{Mesh=$f[0];Pixel=$f[1];Stride=$f[2];Kind=$f[3];Field='Attribute';Dword=$i+4
                Compared=$g.Same;Equal=$g.Equal[$i];Changed=$g.Same-$g.Equal[$i];VariedEqual=$g.Varied[$i]}
        }
    }
    for ($i=0;$i -lt 64;$i++) {
        if (!$g.Sites[$i]) { continue }
        [pscustomobject]@{Mesh=$f[0];Pixel=$f[1];Stride=$f[2];Kind=$f[3];Field='Descriptor';Dword=$i*8
            Compared=$g.Sites[$i];Equal=$g.Sites[$i]-$g.Changed[$i];Changed=$g.Changed[$i];VariedEqual=$null}
    }
    $summary.Add([pscustomobject]@{Mesh=$f[0];Pixel=$f[1];Stride=$f[2];Kind=$f[3];Compared=$g.Compared
        SameTopology=$g.Same;ChangedTopology=$g.Compared-$g.Same;OtherRisk=$g.Risk
        AttributeWords=$g.Equal.Length;AlwaysEqualOnMatched=$stable;AlwaysVariedEqualOnMatched=$useful
        AuthorizesReplay=$false})
}
$summary | Export-Csv -LiteralPath $lanes -NoTypeInformation -Encoding UTF8
if ($details40) { $details40 | Export-Csv -LiteralPath $histogram -NoTypeInformation -Encoding UTF8 }
