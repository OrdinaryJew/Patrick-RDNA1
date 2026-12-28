# Retired PREP witnesses and independent dispatch audits have overlapping
# coverage. Do not add the two populations or extrapolate either to all draws.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test39-gates.csv'
$byPair=Join-Path $Output 'test39-gate-pairs.csv'
foreach ($path in $dest,$byPair) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
$raw=Join-Path $Output 'patrick-gates38.txt'
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '39' -or $meta.Rendering39 -notin 'Candidate','Control') { return }
# A separate launch bucket retains startup errors. Match the validated
# manual marker exactly and use its half-open 180-second interval.
$windows=[ordered]@{Session=0L}
function Read-Receipt37([string]$Name) {
    $path=Join-Path $Output $Name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$captures=@(Read-Receipt37 'test39-capture.csv')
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
            foreach ($id in $windows.Keys) {
                if ($id -ne 'Session' -and ($at -lt $windows[$id] -or $at -ge $windows[$id]+180000)) { continue }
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
}
$totals=$counts['Session']
$allOk=$valid -and !$totals[7] -and $meta.Rendering39 -ceq 'Candidate' -and
    $meta.IndirectTrialRequested -eq 'True'
function Get-Skips38([string]$Id,[int[]]$Bins) {
    [ordered]@{
        Segment=$Id; Arm=$meta.Rendering39; Capture=$meta.CaptureMode
        Evidence=if (!$present) { 'No receipts' } elseif (!$valid) { 'Malformed' }
            elseif ($totals[7]) { 'Audit conflict' } elseif (!$allOk) { 'Unexpected arm' }
            elseif (($Bins[0]+$Bins[2]) -and (!$qualified -or !$resident -or $requested -ne '1')) { 'Missing admission proof' }
            elseif ($Bins[0]+$Bins[2]) { 'Stored skip' } elseif ($Bins[1]+$Bins[3]) { 'Direct vertex only' }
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
        StoredSkipObserved=($allOk -and $requested -eq 1 -and $qualified -gt 0 -and $resident -gt 0 -and ($Bins[0]+$Bins[2]) -gt 0)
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
    [pscustomobject](Get-Skips38 $id $counts[$id])
}
$summary | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($r in $summary) {
    if ($r.Segment -eq 'Session' -or $r.Arm -ne 'Candidate') { continue }
    Write-Host "  $($r.Segment)    Early geometry selection    $($r.Evidence)"
    if ($null -ne $qualified) { Write-Host "  Geometry bank $resident    Resident keys $qualified of $confirmed confirmed" }
    Write-Host "  Sampled stored skips $($r.StoredCommandSkips)    Direct vertex skips $($r.DirectVertexCommandSkips)"
    Write-Host "  Separate GPU audits    Stored $($r.StoredDispatchAudits)    Direct vertex $($r.DirectVertexDispatchAudits)"
}
