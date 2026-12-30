# Retired PREP witnesses and independent dispatch audits have overlapping
# coverage. Do not add the two populations or extrapolate either to all draws.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test50-gates.csv'
$byPair=Join-Path $Output 'test50-gate-pairs.csv'
foreach ($path in $dest,$byPair) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
$raw=Join-Path $Output 'patrick-gates38.txt'
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '50' -or $meta.Rendering50 -notin 'Candidate','Control') { return }
# A separate launch bucket retains startup errors. Match the validated
# manual marker exactly and use its half-open 180-second interval.
$windows=[ordered]@{Session=0L}
function Read-Receipt37([string]$Name) {
    $path=Join-Path $Output $Name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$captures=@(Read-Receipt37 'test50-capture.csv')
$markers=@(Read-Receipt37 'markers.csv')
if ($captures.Count -gt 16) { return }
foreach ($r in $captures) {
    $id=$r.Segment
    if (!($id -cmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z')) { continue }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($r.Mode -cne $meta.CaptureMode -or $r.ManualEnded -ne 'True' -or $r.ManualComplete -ne 'True' -or
        $r.Status -cne 'Complete' -or $r.BenchmarkEligible -ne 'True' -or
        @($captures | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $mark=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($mark.Count -ne 1 -or $mark[0].Seconds -ne '180') { continue }
    $path=Join-Path $Output "$id\capture-clock.txt"
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64KB) { continue }
    try {
        $clock=Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
        if ($clock.Scene -cne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180') { continue }
        $inv=[Globalization.CultureInfo]::InvariantCulture
        $when=[DateTimeOffset]::Parse($mark[0].StartUTC,$inv)
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ($start -ne $when -or ($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
        $ms=$when.ToUnixTimeMilliseconds()
        if ($ms -lt 1000000000000L -or $ms -gt 9999999999999L) { continue }
        $windows[$id]=$ms
    } catch { continue }
}


$ready=Join-Path $Output 'patrick-closure38.txt'
$resident=$null; $qualified=$null; $requested=$null; $confirmed=$null
if ([IO.File]::Exists($ready) -and [IO.FileInfo]::new($ready).Length -lt 256 -and
    [IO.File]::ReadAllText($ready) -cmatch '\AResidentRows,QualifiedKeys,Requested,ConfirmedKeys\r?\n([0-9]{1,4}),([0-9]{1,5}),([01]),([0-9]{1,5})\r?\n\z') {
    $resident=[int]$Matches[1]; $qualified=[int]$Matches[2]; $requested=$Matches[3]; $confirmed=[int]$Matches[4]
    if ($qualified -gt $confirmed -or $resident -gt 2048 -or $confirmed -gt 74898) { $qualified=$null; $confirmed=$null }
}
$present=[IO.File]::Exists($raw)
$valid=$present
# A retired PREP command and a matching nonempty bank command are required
# for comparison. Keep multiplicity when many commands share a timestamp.
$storedKinds42=@{}
$storedRows=[Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
$bin41=@{}
$indices41=@{}
foreach ($id in $windows.Keys) {
    $bin41[$id]=[int[]]::new(18)
    $indices41[$id]=0L
}
$counts=@{}
$breakdown=@{}
foreach ($id in $windows.Keys) {
    $breakdown[$id]=@{}
}
$codes=@{StoredSkip=0;VertexSkip=1;StoredAudit=2;VertexAudit=3;Empty=4;Multi=5;Oversize=6;Invalid=7;Sealed=8;Unsealed=9;Writes=10;Tables=11;Promoted=12;MissingRoot=13;Unbounded=14;Mutable=15;Budget=16}
foreach ($id in $windows.Keys) { $counts[$id]=[int[]]::new($codes.Count) }
if ($present) {
    $n=0
    if ([IO.FileInfo]::new($raw).Length -gt 40MB) { $valid=$false }
    if ($valid) {
        foreach ($line in [IO.File]::ReadLines($raw)) {
            $n++
            if ($n -eq 1) {
                if ($line -cne 'UtcMs,Mesh,Pixel,Kind,Count') { $valid=$false; break }
                continue
            }
            if ($n -gt 450000 -or $line -cnotmatch '\A([1-9]\d{12}),([0-9a-f]{16}),([0-9a-f]{16}),(StoredSkip|VertexSkip|StoredAudit|VertexAudit|Empty|Multi|Oversize|Invalid|Sealed|Unsealed|Writes|Tables|Promoted|MissingRoot|Unbounded|Mutable|Budget),([0-9]{1,3})\z') {
                $valid=$false; break
            }
            $at=[long]$Matches[1]; $key=$Matches[2]+','+$Matches[3]
            $code=$codes[$Matches[4]]; $value=[int]$Matches[5]
            if (($code -in 0,2 -and ($value -lt 3 -or $value -gt 384 -or ($value%3))) -or
                ($code -eq 1 -and $value -ne 384) -or ($code -ge 3 -and $code -ne 7 -and $value)) {
                $valid=$false; break
            }
            if ($code -eq 0) {
                $eventKey="$at,$key,$value"
                if (!$storedRows.ContainsKey($eventKey)) { $storedRows.Add($eventKey,0) }
                $storedRows[$eventKey]++
                $storedKinds42["$key,$value"]=$true
            }
            foreach ($id in $windows.Keys) {
                if ($id -ne 'Session' -and ($at -lt $windows[$id] -or $at -ge $windows[$id]+180000)) { continue }
                if ($code -eq 0) {
                    $indices41[$id]+=$value
                    if ($id -cne 'Session') {
                        $slot41=[int][math]::Floor(($at-$windows[$id])/10000.0)
                        $bin41[$id][$slot41]++
                    }
                }
                $bins=$breakdown[$id]
                if (!$bins.ContainsKey($key)) {
                    if ($bins.Count -ge 8192) { $valid=$false; break }
                    $bins[$key]=[int[]]::new($codes.Count)
                }
                $bins[$key][$code]++
                $counts[$id][$code]++
            }
            if (!$valid) { break }
        }
    }
    if ($n -le 1) { $valid=$false }
    if ($valid) {
        $file=[IO.File]::OpenRead($raw)
        try { [void]$file.Seek(-1,[IO.SeekOrigin]::End); $valid=($file.ReadByte() -eq 10) }
        finally { $file.Dispose() }
    }
}
$replay=Join-Path $Output 'patrick-replay37.txt'
if ($valid -and $storedRows.Count -and [IO.File]::Exists($replay)) {
    $reader=[IO.File]::OpenText($replay)
    try {
        $stream=$reader.BaseStream
        if ($stream.Length -gt 0 -and $stream.Length -le 40MB) {
            [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
            $complete=$stream.ReadByte() -eq 10
            [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
            if ($complete -and $reader.ReadLine() -ceq 'UtcMs,Mesh,Pixel,Sample,Result,Indices') {
                while ($storedRows.Count -and ($null -ne ($line=$reader.ReadLine()))) {
                    if ($line -cmatch '\A([1-9][0-9]{12},[a-f0-9]{16},[a-f0-9]{16}),Command,Full,([1-9][0-9]{0,2})\z') {
                        $eventKey=$Matches[1]+','+$Matches[2]
                        if ($storedRows.ContainsKey($eventKey)) {
                            $storedRows[$eventKey]--
                            if (!$storedRows[$eventKey]) { [void]$storedRows.Remove($eventKey) }
                        }
                    }
                }
            }
        }
    } finally { $reader.Dispose() }
}
$totals=$counts['Session']
$allOk=$valid -and !$totals[7] -and $meta.Rendering50 -ceq 'Candidate' -and
    $meta.IndirectTrialRequested -eq 'True' -and $meta.Static41 -ceq 'Candidate' -and $meta.SharedIndex42 -ceq 'True' -and $meta.Stored42 -cin 'Control','Candidate' -and
    ($meta.Stored42 -ceq 'Candidate' -or !($totals[0]+$totals[2])) -and !$storedRows.Count
# A diagnostic can qualify an already resident row after launch. Preserve the
# launch counts and require a second, independently retired offer as evidence.
$online42=$false
$v42=Join-Path $Output 'patrick-visibility42.txt'
if ($allOk -and $meta.CaptureMode -ceq 'Diagnostic' -and $meta.ProfileGpu -ceq 'True' -and
    $null -ne $qualified -and $resident -gt 0 -and $requested -eq '1' -and
    [IO.File]::Exists($v42) -and [IO.FileInfo]::new($v42).Length -lt 8MB) {
    $reader42=[IO.File]::OpenText($v42)
    try {
        if ($reader42.ReadLine() -ceq 'UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency') {
            while ($null -ne ($row42=$reader42.ReadLine())) {
                if ($row42 -cmatch '\A[1-9]\d{12},\d+,[a-f0-9]{16},([a-f0-9]{16},[a-f0-9]{16}),2,Stored,(?!0{16},)[a-f0-9]{16},([1-9]\d{0,2}),\d+,\d+,\d+\z' -and
                    $storedKinds42[$Matches[1]+','+$Matches[2]]) { $online42=$true; break }
            }
        }
    } finally { $reader42.Dispose() }
}
function Get-Skips38([string]$Id,[int[]]$Bins) {
    [ordered]@{
        Segment=$Id; Arm=$meta.Rendering50; StaticArm=$meta.Stored42; Capture=$meta.CaptureMode
        Evidence=if (!$present) { 'No receipts' } elseif (!$valid) { 'Malformed' }
            elseif ($totals[7]) { 'Audit conflict' } elseif ($storedRows.Count) { 'Unpaired bank command' }
            elseif (!$allOk) { 'Unexpected arm' }
            elseif (($Bins[0]+$Bins[2]) -and ((!$qualified -and !$online42) -or !$resident -or $requested -ne '1')) { 'Missing admission proof' }
            elseif ($Bins[0]) { 'Stored skip' } elseif ($Bins[2]) { 'Stored audit only' }
            elseif ($Bins[1]+$Bins[3]) { 'Direct vertex only' }
            else { 'No confirmed skip' }
        ResidentRows=$resident; QualifiedKeys=$qualified; Requested=$requested; ConfirmedKeys=$confirmed
        ConfirmedWithoutSlot=if ($null -ne $qualified) { $confirmed-$qualified } else { $null }
        StoredCommandSkips=$Bins[0]; DirectVertexCommandSkips=$Bins[1]
        StoredDispatchAudits=$Bins[2]; DirectVertexDispatchAudits=$Bins[3]
        ZeroInput=$Bins[4]; MultipleGroups=$Bins[5]; Oversize=$Bins[6]; Invalid=$Bins[7]
        SampledWriteRisk=$Bins[10]; SampledTableOrHeap=$Bins[11]; SampledPromoted=$Bins[12]
        SampledIncompleteRoot=$Bins[13]; SampledUnbounded=$Bins[14]; SampledMutable=$Bins[15]
        SampledBudget=$Bins[16]
        SealedInputs=$Bins[8]; UnsealedInputs=$Bins[9]
        OnlineQualificationObserved=$online42
        StoredSkipObserved=($allOk -and $requested -eq 1 -and ($qualified -gt 0 -or $online42) -and $resident -gt 0 -and $Bins[0] -gt 0)
        DirectVertexObserved=($allOk -and ($Bins[1]+$Bins[3]) -gt 0)
        RoadIdentityVerified=$false
    }
}
if (!$valid) { foreach ($id in $windows.Keys) { [array]::Clear($counts[$id],0,$codes.Count); $breakdown[$id].Clear() } }
$detail=foreach ($id in $windows.Keys) {
    foreach ($key in $breakdown[$id].Keys) {
        $row=Get-Skips38 $id $breakdown[$id][$key]
        $row.Mesh,$row.Pixel=$key.Split(',')
        [pscustomobject]$row
    }
}
if ($detail) { $detail | Export-Csv -LiteralPath $byPair -NoTypeInformation }
$summary=foreach ($id in $windows.Keys) {
    $record=Get-Skips38 $id $counts[$id]
    $record.ReceiptsPaired=($valid -and !$storedRows.Count)
    $record.SampledStoredTriangles=if ($valid) { [long]($indices41[$id]/3) } else { $null }
    $record.StoredByWindow=if ($valid -and $id -cne 'Session') { $bin41[$id] -join ':' } else { $null }
    [pscustomobject]$record
}
$summary | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($r in $summary) {
    if ($r.Segment -eq 'Session' -or $r.Arm -ne 'Candidate') { continue }
    Write-Host "  $($r.Segment)    Early geometry selection    $($r.Evidence)"
    if ($null -ne $qualified) { Write-Host "  Geometry bank $resident    Resident keys $qualified of $confirmed confirmed" }
    Write-Host "  Sampled stored skips $($r.StoredCommandSkips)    Direct vertex skips $($r.DirectVertexCommandSkips)"
    if ($r.StoredCommandSkips -and $r.StoredSkipObserved) {
        Write-Host "  Paired bank commands pending witness check $($r.StoredCommandSkips)    Sampled triangle slots $($r.SampledStoredTriangles)"
    }
    Write-Host "  Separate GPU audits    Stored $($r.StoredDispatchAudits)    Direct vertex $($r.DirectVertexDispatchAudits)"
}
