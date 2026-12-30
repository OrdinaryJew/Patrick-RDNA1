# Reconcile the sealed input, resident bank and retired command evidence.
# GPU-only observations can explain a failure, never authorize replay.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test47-readiness.csv'
$device=Join-Path $Output 'test47-device.csv'
foreach ($path in $summary,$device) { Assert-PlainPath $path; [IO.File]::Delete($path) }

function Read-Small43([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
function Get-Start43($Cap) {
    $id=$Cap.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z') { return }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($Cap.Mode -cne $meta.CaptureMode -or $Cap.Status -cne 'Complete' -or $Cap.ManualEnded -cne 'True' -or
        $Cap.ManualComplete -cne 'True' -or $Cap.BenchmarkEligible -cne 'True') { return }
    $mark=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($mark.Count -ne 1 -or $mark[0].Seconds -cne '180') { return }
    $path=Join-Path $Output "$id\capture-clock.txt"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64KB) { return }
    try {
        $clock=Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
        $inv=[Globalization.CultureInfo]::InvariantCulture
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ($clock.Scene -ceq $scene -and $clock.Marked -ceq 'True' -and $clock.RequestedSeconds -ceq '180' -and
            [DateTimeOffset]::Parse($mark[0].StartUTC,$inv) -eq $start -and ($end-$start).Ticks -eq [TimeSpan]::FromSeconds(180).Ticks) {
            $start.ToUnixTimeMilliseconds()
        }
    } catch { return }
}
$profile=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profile
if (![IO.File]::Exists($profile) -or [IO.FileInfo]::new($profile).Length -gt 64KB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '47' -or $meta.CaptureMode -cnotin 'Clean','Diagnostic' -or
    $meta.Rendering47 -cne 'Candidate' -or $meta.SharedIndex42 -cne 'True' -or $meta.Static41 -cne 'Candidate' -or
    $meta.Stored42 -cne 'Candidate' -or $meta.ProfileGpu -cne ([string]($meta.CaptureMode -ceq 'Diagnostic'))) { return }
$caps=@(Read-Small43 'test47-capture.csv')
$markers=@(Read-Small43 'markers.csv')
if (!$caps.Count -or $caps.Count -gt 16) { return }
$windows=[ordered]@{}
foreach ($cap in $caps) {
    $id=$cap.Segment
    if (@($caps | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $start=Get-Start43 $cap
    if ($start -ge 1000000000000L -and $start -le 9999999999999L) { $windows[$id]=$start }
}
if (!$windows.Count) { return }

# Bounded native diagnostics. Reject the entire file on truncation, repeats
# or impossible flags. Keep direct draws, strides and shader pairs apart.
function Read-Device43([string]$Path) {
    Assert-PlainPath $Path
    if ($meta.CaptureMode -cne 'Diagnostic') { return 'Disabled' }
    if (![IO.File]::Exists($Path)) { return 'Missing' }
    $header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Dword,Bytes,Status,PriorLaunch,EarlierEpoch,SameShape,SameAttributes,SamePositions,Conflicted,Stored,Direct,ComparedMask,ChangedMask'
    $seen=@{}
    $reader=[IO.File]::OpenText($Path)
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length -or $stream.Length -gt 2MB) { return 'Invalid' }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return 'Invalid' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return 'Invalid' }
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($seen.Count -ge 4096 -or $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,20},(?:[a-f0-9]{16},){3}(?:[0-9]{1,10},){2}[1-9][0-9]{0,4},(?:Paired|Missing),(?:[01],){8}[0-9]{1,5},[0-9]{1,5}\z') { return 'Invalid' }
            $f=$line.Split(',')
            $ms=[long]$f[0]; $dword=[long]$f[6]; $bytes=[int]$f[7]; $paired=$f[8] -ceq 'Paired'
            $prior=[int]$f[9]; $same=[int]$f[10]; $shape=[int]$f[11]; $attr=[int]$f[12]; $pos=[int]$f[13]
            $compared=[int]$f[17]; $changed=[int]$f[18]
            $key=$f[2]+'/'+$dword
            if ($seen[$key] -or [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or
                [long]$f[5] -gt [uint32]::MaxValue -or $dword -gt [uint32]::MaxValue -or
                $bytes -gt 32768 -or ($dword -ne 40 -and $bytes -gt 1024) -or
                $prior+$same -gt 1 -or $shape -gt $prior+$same -or $attr -gt $shape -or $pos -gt $shape -or
                (!$paired -and ($prior -or $same -or $f[14] -ne '0' -or $f[15] -ne '0')) -or
                $compared -notin 0,65535 -or $changed -gt $compared -or
                ($compared -and (!$paired -or $dword -ne 8 -or $bytes -ne 64))) { return 'Invalid' }
            $seen[$key]=$true
            foreach ($id in $windows.Keys) {
                if ($ms -lt $windows[$id] -or $ms -ge $windows[$id]+180000) { continue }
                $sites=$buckets[$id]
                $siteKey=$f[3,4,5,6,7,16] -join '/'
                if (!$sites.ContainsKey($siteKey)) {
                    $sites[$siteKey]=[ordered]@{Segment=$id;Mesh=$f[3];Pixel=$f[4];Stride=$f[5];Dword=$dword
                        Bytes=$bytes;Direct=$f[16];Attempts=0;Missing=0;Paired=0
                        PriorLaunch=0;EarlierEpoch=0;SameShape=0;SameAttributes=0;SamePositions=0
                        PriorAllMatched=0;EarlierAllMatched=0;AttributesMatchPositionsChanged=0
                        Conflicted=0;DigestPersisted=0;Compared=0;Changed=0;ChangedWordUnion=0;AuthorizesReplay=$false}
                }
                $a=$sites[$siteKey]
                $a.Attempts++
                if (!$paired) { $a.Missing++; continue }
                $a.Paired++; $a.PriorLaunch+=$prior; $a.EarlierEpoch+=$same
                $a.SameShape+=$shape; $a.SameAttributes+=$attr; $a.SamePositions+=$pos
                $a.Conflicted+=[int]$f[14]; $a.DigestPersisted+=[int]$f[15]
                if ($attr -and $pos -and $f[14] -eq '0') { $a.PriorAllMatched+=$prior; $a.EarlierAllMatched+=$same }
                if ($attr -and !$pos) { $a.AttributesMatchPositionsChanged++ }
                if ($compared) { $a.Compared++ }
                if ($changed) { $a.Changed++; $a.ChangedWordUnion=$a.ChangedWordUnion -bor $changed }
            }
        }
    } finally { $reader.Dispose() }
    if (!$seen.Count) { return 'Empty' }
    if ($seen.Count -eq 4096) { return 'AtLimit' }
    return 'Sampled'
}
$buckets=@{}
foreach ($id in $windows.Keys) { $buckets[$id]=@{} }
$status=Read-Device43 (Join-Path $Output 'patrick-device43.txt')
if ($status -in 'Sampled','AtLimit') {
    $sites=foreach ($id in $windows.Keys) {
        foreach ($key in ($buckets[$id].Keys | Sort-Object)) { [pscustomobject]($buckets[$id][$key]) }
    }
    if ($sites) { $sites | Export-Csv -LiteralPath $device -NoTypeInformation }
}

# Static41 pairs each witness with a gate and a retired bank command. A late
# replay, packed index page, visibility result or matching chart cannot add
# a command here. Missing or ambiguous evidence produces a blank, never zero.
$gates=@(Read-Small43 'test47-gates.csv')
$proof=@(Read-Small43 'test47-static-evidence.csv')
$outcomes=@(Read-Small43 'test47-outcomes.csv')
$road=@(Read-Small43 'test47-road-coverage.csv')
$charts=$null
if ($meta.CaptureMode -ceq 'Diagnostic' -and $road.Count -eq 1 -and $road[0].AuthorizesReplay -ceq 'False' -and
    $road[0].ConfirmedRoad -ceq 'False' -and $road[0].CandidateCharts -cmatch '\A[0-9]{1,8}\z') { $charts=$road[0].CandidateCharts }
function Get-Counter43($Value) {
    if ($Value -cmatch '\A[0-9]{1,17}\z') { [long]$Value }
}
$rows=foreach ($id in $windows.Keys) {
    $g=@($gates | Where-Object Segment -ceq $id)
    $s=@($proof | Where-Object Segment -ceq $id)
    $o=@($outcomes | Where-Object Segment -ceq $id)
    $valid=$g.Count -eq 1 -and $s.Count -eq 1 -and $o.Count -eq 1
    $g=$g[0]; $s=$s[0]; $o=$o[0]
    $valid=$valid -and $g.Capture -ceq $meta.CaptureMode -and $o.Capture -ceq $meta.CaptureMode -and
        $g.Arm -ceq 'Candidate' -and $g.StaticArm -ceq 'Candidate' -and $s.StaticArm -ceq 'Candidate' -and
        $o.StoredArm -ceq 'Candidate' -and $g.ReceiptsPaired -ceq 'True' -and $s.ReceiptsValid -ceq 'True' -and
        $g.Invalid -ceq '0' -and $g.Evidence -cin 'Stored skip','Stored audit only','Direct vertex only','No confirmed skip' -and
        $s.FullStored -cmatch '\A(0|[1-9][0-9]{0,5})\z' -and $s.FullStored -ceq $g.StoredCommandSkips -and
        $s.FullStored -ceq $o.SampledFullStoredCommands -and $o.CommandEvidence -ceq $s.Evidence -and
        $s.StoredTriangleSlots -cmatch '\A[0-9]{1,8}\z' -and $s.StoredTriangleSlots -ceq $g.SampledStoredTriangles -and
        [long]$s.StoredTriangleSlots -ge [long]$s.FullStored -and [long]$s.StoredTriangleSlots -le 128*[long]$s.FullStored
    if ($valid -and $s.FullStored -cne '0') {
        $valid=$g.StoredSkipObserved -ceq 'True' -and $g.Evidence -ceq 'Stored skip' -and
            $s.Evidence -ceq 'Stored mesh bypass confirmed' -and $g.Requested -ceq '1' -and
            $g.ResidentRows -cmatch '\A[1-9][0-9]{0,3}\z' -and [int]$g.ResidentRows -le 2048 -and
            (($g.QualifiedKeys -cmatch '\A[1-9][0-9]{0,4}\z') -or
                ($meta.CaptureMode -ceq 'Diagnostic' -and $g.OnlineQualificationObserved -ceq 'True'))
    } elseif ($valid) {
        $valid=$g.StoredSkipObserved -ceq 'False' -and $g.Evidence -cne 'Stored skip' -and
            $s.Evidence -cin 'Indexed only','No sampled replacement'
    }
    $r=[ordered]@{Segment=$id;Capture=$meta.CaptureMode;ReceiptsValid=$valid;Finding='Inconclusive'
        FullStored=$null;TriangleSlots=$null;IndexedWithLiveAttributes=$null;SourceAttempts=$null;SourceKeys=$null
        DescriptorTable=$null;Guarded=$null;WriteRisk=$null;MissingRoot=$null;Limit=$null;ResidentKeysAtLaunch=$null
        PriorOffers=$null;SessionOffers=$null;StoredQueriesPassingDepthStencil=$null
        DeviceFile=$status;DeviceSitePairs=$null;SessionCandidateCharts=$charts;RoadIdentityVerified=$false
        Scope='FullStored covers indirect commands. Check test47-direct.csv for direct skips. No savings inferred.'}
    if ($status -in 'Sampled','AtLimit','Empty') {
        $r.DeviceSitePairs=0
        foreach ($site in $buckets[$id].Values) { $r.DeviceSitePairs+=$site.Paired }
    }
    if ($valid) {
        $r.FullStored=[int]$s.FullStored; $r.TriangleSlots=[int]$s.StoredTriangleSlots
        $r.IndexedWithLiveAttributes=Get-Counter43 $s.IndexedWithLiveAttributes
        $r.SourceAttempts=Get-Counter43 $s.source41_attempts
        $r.SourceKeys=Get-Counter43 $s.source41_keys
        $r.DescriptorTable=Get-Counter43 $s.source41_table
        $r.Guarded=Get-Counter43 $s.source41_guarded
        $r.WriteRisk=Get-Counter43 $s.source41_risk
        $r.MissingRoot=Get-Counter43 $s.source41_root
        $r.Limit=Get-Counter43 $s.source41_limit
        $r.ResidentKeysAtLaunch=Get-Counter43 $g.QualifiedKeys
        $r.PriorOffers=Get-Counter43 $o.replay42_prior_offer
        $r.SessionOffers=Get-Counter43 $o.replay42_session_offer
        if ($o.VisibilityFile -ceq 'Sampled') { $r.StoredQueriesPassingDepthStencil=Get-Counter43 $o.StoredWithPassedSamples }
        $r.Finding=if ($r.FullStored) { 'Stored mesh bypass confirmed' }
            elseif ($r.PriorOffers -or $r.SessionOffers) { 'Offered but no confirmed stored sample' }
            elseif ($r.SourceAttempts -and $r.SourceKeys -eq 0) { 'No verified source key' }
            elseif ($r.ResidentKeysAtLaunch -eq 0) { 'No eligible key at launch' }
            else { 'No confirmed stored sample' }
    }
    Write-Host "  $id    Indirect replay    $($r.Finding)    GPU input observations    $status"
    if ($valid) {
        Write-Host "  Verified inputs    $($r.SourceKeys) of $($r.SourceAttempts)    Full indirect skips sampled    $($r.FullStored)"
        Write-Host "  Index reuse with live vertices    $($r.IndexedWithLiveAttributes)    Excluded from full skips"
    }
    [pscustomobject]$r
}
$rows | Export-Csv -LiteralPath $summary -NoTypeInformation
