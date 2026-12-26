# Keep three different units separate. A draw is a command in the
# ordered pool, a page is a sampled first group with checked indices, and
# a replay is a direct dispatch replaced by resident vertex and index data.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$result=Join-Path $Output 'test26-replay.csv'
$details=Join-Path $Output 'test26-pages.csv'
foreach ($file in $result,$details) {
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
function Read-StaticNote24([string]$Path) {
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 16384) { return }
    try { Get-Content -LiteralPath $Path -Raw | ConvertFrom-StringData } catch { return }
}
function Get-StaticRate24([long]$Count,[long]$Total) {
    if ($Total -gt 0 -and $Count -ge 0 -and $Count -le $Total) {
        [math]::Round(100.0*$Count/$Total,6)
    }
}
$meta=Read-StaticNote24 "$Output\active-profile.txt"
if ($meta.Generation -ne '26' -or $meta.CaptureMode -notin 'Clean','Diagnostic','AMD Profile') { return }
$bank=Read-StaticNote24 "$Output\patrick-static24.txt"
$on=$meta.StaticGeometryRequested -eq 'True'
$profiled=($meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -ne 'Clean')
$receipt=($meta.StaticGeometryRequested -in 'True','False' -and
    (!$meta.LocalReuseRequested -or $meta.LocalReuseRequested -eq $meta.StaticGeometryRequested) -and
    $bank.Requested -eq $meta.StaticGeometryRequested -and $bank.Invalid -eq 'False' -and
    $bank.Records -match '^\d{1,5}$' -and $bank.Pages -match '^\d{1,5}$' -and
    $bank.ResidentKeys -match '^\d{1,5}$' -and $bank.UploadBytes -match '^\d{1,8}$' -and
    [int]$bank.Records -le 65536 -and [int]$bank.ResidentKeys -le [int]$bank.Records -and
    [int]$bank.Pages -le [int]$bank.Records -and [int]$bank.UploadBytes -le 16MB -and
    (([int]$bank.ResidentKeys -eq 0) -eq ([int]$bank.UploadBytes -eq 0)) -and
    ($on -or [int]$bank.Records -eq 0))
$totalsPath=Join-Path $Output 'probe-totals.csv'
$compiled=$null; $fallback=$null; $probeRows=@()
if ([IO.File]::Exists($totalsPath) -and [IO.FileInfo]::new($totalsPath).Length -le 1MB) {
    $probeRows=@(Import-Csv -LiteralPath $totalsPath)
    if ($probeRows.Count -eq 1) {
        $compiled=$probeRows[0].hybrid23_compiled_total
        $fallback=$probeRows[0].hybrid23_fallback_total
    }
}
# A failed specialized index shader falls back to a generic path that
# cannot attest to its reserved marker. Suppress all page attribution.
$trusted=($receipt -and $fallback -eq '0' -and
    ([int]$bank.Pages -eq 0 -or $compiled -match '^[1-9]\d{0,8}$'))
$fields='draws','indirect','direct_multi','external','eligible','misses','replay','avoided_bytes',
    'captured','single','keyed','limited','capture_errors','page_matches','page_faces','verified'

function Read-StaticCounters24($Scope) {
    $file=Join-Path $Scope.Folder 'bottleneck-windows.csv'
    # Opening and manual windows overlap. Never sum both to infer session
    # totals. Only the session may use the final native counter snapshot,
    # and only in the absence of a dedicated session window table.
    if (![IO.File]::Exists($file)) {
        if ($Scope.Manual -or $probeRows.Count -ne 1 -or
            $probeRows[0].native_present_ok_total -notmatch '^[1-9][0-9]{0,11}$') { return }
        $snapshot=@{}
        foreach ($key in $fields) {
            $value=$probeRows[0].('static24_'+$key+'_total')
            if ($value -notmatch '^[0-9]{1,17}$') { return }
            $snapshot[$key]=[long]$value
        }
        $Scope.Counts=$snapshot
        $Scope.Presents=[long]$probeRows[0].native_present_ok_total
        $Scope.CounterSource='Last native snapshot'
        return
    }
    if ([IO.FileInfo]::new($file).Length -gt 32MB) { return }
    $totals=@{}; $seen=@{}
    foreach ($key in $fields) { $totals[$key]=0L }
    $invalid=$false
    foreach ($w in (Import-Csv -LiteralPath $file)) {
        $Scope.Seen++
        if ($Scope.Seen -gt 2048) { return }
        if ($w.Complete -ne 'True' -or $w.native_present_ok_delta -eq '0') { continue }
        if ($w.StartSecond -notmatch '^(0|[1-9]\d{0,6})$' -or $seen.ContainsKey($w.StartSecond) -or
            $w.native_present_ok_delta -notmatch '^[1-9]\d{0,8}$') { $invalid=$true; continue }
        $seen[$w.StartSecond]=$true
        if ($Scope.Manual -and ([int]$w.StartSecond -gt 170 -or [int]$w.StartSecond % 10 -ne 0)) {
            $invalid=$true; continue
        }
        $Scope.Used++
        $Scope.Presents+=[long]$w.native_present_ok_delta
        foreach ($key in $fields) {
            $value=$w.('static24_'+$key+'_delta')
            if ($value -notmatch '^[0-9]{1,15}$') { $invalid=$true; continue }
            $totals[$key]+=[long]$value
        }
    }
    if (!$Scope.Used -or $invalid -or ($Scope.Manual -and ($Scope.Seen -ne 18 -or $Scope.Used -ne 18))) { return }
    $Scope.Counts=$totals
    $Scope.CounterSource='Complete windows'
}
function New-StaticScope24($Segment,$Folder,[long]$Start,[long]$End) {
    $scope=@{Segment=$Segment;Folder=$Folder;Manual=($Segment -ne 'Session');Start=$Start;End=$End
        CounterSource='Unavailable';Seen=0;Used=0;Presents=0L;Counts=$null;Pairs=@{};Timing=@{};TileRows=0;BadIndices=0}
    Read-StaticCounters24 $scope
    $n=$scope.Counts
    $scope.DrawBalance=($null -ne $n -and $n.draws -eq ($n.indirect+$n.direct_multi+$n.external+$n.eligible) -and
        $n.eligible -eq ($n.misses+$n.replay) -and
        [decimal]$n.avoided_bytes -ge 1280*[decimal]$n.replay -and
        [decimal]$n.avoided_bytes -le 33536*[decimal]$n.replay)
    $scope.SampleBalance=($null -ne $n -and $n.page_matches -le $n.verified -and
        $n.page_faces -ge $n.page_matches -and [decimal]$n.page_faces -le 128*[decimal]$n.page_matches -and
        (!$n.page_matches -or ($profiled -and $receipt -and $on -and [int]$bank.Pages -gt 0)))
    $scope.CaptureBalance=($null -ne $n -and $n.keyed -le $n.single -and $n.single -le $n.captured)
    $scope.ReplayValid=($receipt -and $on -and $scope.DrawBalance -and
        (!$n.replay -or [int]$bank.ResidentKeys -gt 0))
    $scope.PageValid=($trusted -and $on -and $scope.SampleBalance -and $profiled)
    $scope
}
function Add-StaticTiming24($Scope) {
    if (!$Scope.Manual -or !$profiled) { return }
    $file=Join-Path $Scope.Folder 'mesh-sensitivity.csv'
    $summary=Join-Path $Scope.Folder 'gpu-summary.csv'
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 4MB -or
        ![IO.File]::Exists($summary) -or [IO.FileInfo]::new($summary).Length -gt 1MB) { return }
    $gpu=@(Import-Csv -LiteralPath $summary)
    if ($gpu.Count -ne 1 -or $gpu[0].TimingStatus -ne 'OK' -or $gpu[0].LostMarks -ne '0' -or
        $gpu[0].Frames -notmatch '^[1-9]\d{0,6}$' -or $gpu[0].Windows -notmatch '^[1-9]\d{0,5}$') { return }
    foreach ($m in (Import-Csv -LiteralPath $file)) {
        if ($m.Program -cnotmatch '^mesh (compute|raster): \[mesh ([0-9a-f]{16}), pixel ([0-9a-f]{16})\]$') { continue }
        $key=$Matches[2]+'-'+$Matches[3]+'-'+$Matches[1]
        $Scope.Timing[$key]=if (!$Scope.Timing.ContainsKey($key) -and $m.TimingStatus -eq 'OK' -and
            $m.Frames -eq $gpu[0].Frames -and $m.Windows -eq $gpu[0].Windows -and
            $m.MeanMs -match '^\d{1,6}(\.\d{1,12})?([eE]-\d{1,2})?$') { [double]$m.MeanMs }
    }
}
$scopes=@(New-StaticScope24 'Session' $Output 0 253402300800000)
$driveFile=Join-Path $Output 'test26-capture.csv'
if ([IO.File]::Exists($driveFile) -and [IO.FileInfo]::new($driveFile).Length -le 1MB) {
    $drives=@(Import-Csv -LiteralPath $driveFile)
    foreach ($drive in $drives) {
        if ($drive.ManualComplete -ne 'True' -or $drive.BenchmarkEligible -ne 'True' -or
            $drive.Mode -ne $meta.CaptureMode -or $drive.Status -ne 'Complete' -or
            $drive.Segment -cnotmatch '^(Manual\d{1,6})-\d{1,20}$') { continue }
        $scene=$Matches[1]
        if (@($drives | Where-Object { $_.Segment -eq $drive.Segment }).Count -ne 1) { continue }
        $folder=Join-Path $Output $drive.Segment
        $clock=Read-StaticNote24 "$folder\capture-clock.txt"
        if ($clock.Scene -ne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180') { continue }
        try {
            $culture=[Globalization.CultureInfo]::InvariantCulture
            $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$culture).ToUnixTimeMilliseconds()
            $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$culture).ToUnixTimeMilliseconds()
        } catch { continue }
        if ($end-$start -ne 180000) { continue }
        $manual=New-StaticScope24 $drive.Segment $folder $start $end
        Add-StaticTiming24 $manual
        $scopes+=$manual
    }
}

# Tile observations carry the UTC stamp of the recorded command. Counter
# snapshots can retire later. Do not require equality at clock boundaries
# or infer a hit for a pair solely from the aggregate native counter.
$tiles=Join-Path $Output 'patrick-tiles23.txt'
$header='UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source'
$syntax='^\d{13},\d{1,18},[0-9a-f]{16},[0-9a-f]{16},[01],\d{1,10},\d{1,10},\d{1,3},[01],\d{1,3},(?:-|[0-9a-f]{16}),(?:-|[0-9a-f]{16}),\d{1,10},\d{1,3},[01],[01],[01]$'
$bad=0; $lines=0; $tileState='Missing'
if ($profiled -and $on -and [IO.File]::Exists($tiles) -and [IO.FileInfo]::new($tiles).Length -le 16MB) {
    $tileState='Empty'
    foreach ($line in [IO.File]::ReadLines($tiles)) {
        $lines++
        if ($lines -eq 1) {
            if ($line -cne $header) { $tileState='Bad header'; break }
            $tileState='Read'
            continue
        }
        if ($lines -gt 32769) { $bad++; break }
        if ($line.Length -gt 256 -or $line -cnotmatch $syntax) { $bad++; continue }
        $f=$line.Split(',')
        $stamp=[long]$f[0]; $groups=[long]$f[5]; $size=[long]$f[6]; $faces=[int]$f[9]
        $mask=[long]$f[12]; $errors=[int]$f[13]; $page=$f[15] -eq '1'; $keyed=$f[16] -eq '1'
        if ($groups -gt 4294967295 -or $mask -gt 4294967295 -or $size -lt 512 -or $size -gt 4294967295 -or
            [int]$f[7] -lt 1 -or [int]$f[7] -gt 128 -or $faces -gt 128 -or $errors -gt 128 -or
            (!$groups -and ($faces -or $mask -or $errors)) -or
            ((!$faces) -ne ($f[10] -eq '-')) -or ($f[11] -ne '-' -and (!$faces -or $size -gt 32768)) -or
            ($page -and (!$mask -or !$faces -or $errors -or $f[14] -ne '1')) -or
            ($keyed -and ($groups -ne 1 -or $f[4] -ne '1'))) { $bad++; continue }
        $id=$f[2]+'-'+$f[3]
        foreach ($scope in $scopes) {
            if ($stamp -lt $scope.Start -or $stamp -ge $scope.End) { continue }
            $scope.TileRows++
            if (!$scope.Pairs.ContainsKey($id)) {
                $scope.Pairs[$id]=@{Mesh=$f[2];Pixel=$f[3];Rows=0;Live=0;Faces=0;Bad=0;Full=0;Matched=0
                    Single=0;Multi=0;Indirect=0;Sources=0;SinglePages=0;SourcePages=0;Epochs=@{}}
            }
            $g=$scope.Pairs[$id]; $g.Rows++
            if ($errors) { $scope.BadIndices+=$errors; $g.Bad+=$errors; continue }
            if (!$faces) { continue }
            $g.Live++; $g.Faces+=$faces; $g.Epochs[$f[1]]=$true
            if ($f[4] -eq '0') { $g.Indirect++ }
            elseif ($groups -eq 1) { $g.Single++; if ($page) { $g.SinglePages++ } }
            else { $g.Multi++ }
            if ($keyed) { $g.Sources++; if ($page) { $g.SourcePages++ } }
            if ($page) { $g.Full++; $g.Matched+=$faces }
        }
    }
    if ($bad) { $tileState='Incomplete or invalid rows' }
}
$report=foreach ($scope in $scopes) {
    $n=$scope.Counts
    $valid=$scope.ReplayValid
    $sample=$scope.PageValid
    $capture=($receipt -and $on -and $scope.CaptureBalance)
    $status=if (!$receipt) { 'Missing, invalid or conflicting native receipt' }
        elseif (!$n) { 'Missing or incomplete counters' }
        elseif (!$on -and ($n.replay -or $n.avoided_bytes -or $n.page_matches -or $n.keyed -or $n.captured)) { 'Unexpected static activity on control' }
        elseif (!$on) { 'Control' }
        elseif (!$scope.DrawBalance) { 'Check draw counter balance' }
        elseif (!$valid) { 'Replay without resident keys' }
        elseif ($n.replay) { 'Resident dispatch bypass observed' }
        elseif ([int]$bank.ResidentKeys -eq 0) { 'No resident replay keys' }
        else { 'No dispatch matched a resident key' }
    $pageStatus=if (!$on) { 'Control' }
        elseif (!$profiled) { 'GPU sampling off' }
        elseif (!$trusted) { 'Unverified specialization or pipeline fallback' }
        elseif (!$sample) { 'Missing or inconsistent sample counters' }
        elseif (!$n.verified) { 'No verified live first group' }
        elseif ($n.page_matches) { 'Full first-group topology observed' }
        else { 'No full first-group match' }
    [pscustomobject][ordered]@{
        Segment=$scope.Segment; Mode=$meta.CaptureMode; ReplayStatus=$status; PageStatus=$pageStatus
        StaticGeometryRequested=$meta.StaticGeometryRequested; Requested=$bank.Requested; Invalid=$bank.Invalid
        CompiledPipelines=$compiled; PipelineFallbacks=$fallback
        Records=$bank.Records; Pages=$bank.Pages; ResidentKeys=$bank.ResidentKeys; UploadBytes=$bank.UploadBytes
        CounterSource=$scope.CounterSource; WindowsSeen=$scope.Seen; CompleteWindows=$scope.Used; Presents=$scope.Presents
        DrawBalance=$scope.DrawBalance; CaptureBalance=$scope.CaptureBalance; SampleBalance=$scope.SampleBalance
        OrderedDraws=$n.draws; Indirect=$n.indirect; DirectMultiGroup=$n.direct_multi; External=$n.external
        EligibleSingleGroup=$(if ($valid) { $n.eligible }); LookupMisses=$(if ($valid) { $n.misses })
        ReplayedDispatches=$(if ($valid) { $n.replay })
        ReplayPctOfEligible=$(if ($valid) { Get-StaticRate24 $n.replay $n.eligible })
        ReplayPctOfOrdered=$(if ($valid) { Get-StaticRate24 $n.replay $n.draws })
        AvoidedOutputBytes=$(if ($valid) { $n.avoided_bytes })
        BypassesPerPresent=$(if ($valid) { [math]::Round($n.replay/[double]$scope.Presents,6) })
        CapturedGroups=$(if ($capture) { $n.captured }); SingleGroupCaptures=$(if ($capture) { $n.single })
        SourceKeyCaptures=$(if ($capture) { $n.keyed }); CaptureLimited=$n.limited; CaptureErrors=$n.capture_errors
        VerifiedLiveFirstGroups=$(if ($sample) { $n.verified }); FullPageMatches=$(if ($sample) { $n.page_matches })
        FullPageFaces=$(if ($sample) { $n.page_faces })
        FullPagePct=$(if ($sample) { Get-StaticRate24 $n.page_matches $n.verified })
        TileFile=$tileState; TileFileRejectedRows=$bad; SampleRows=$scope.TileRows; IndexMismatches=$scope.BadIndices
        Interpretation='GPU samples cover first groups of non-replayed commands. A replay skips one eligible dispatch. Logical output bytes do not measure VRAM or frame time savings.'
    }
}
$report | Export-Csv -LiteralPath $result -NoTypeInformation -Encoding UTF8
$driveProof=@($report | Where-Object Segment -like 'Manual*')
if (!$driveProof.Count) { $driveProof=@($report | Where-Object Segment -eq 'Session') }
foreach ($entry in $driveProof) {
    Write-Host "Patrick Assets    $($entry.Segment)    $($entry.ReplayStatus)"
    if ($null -ne $entry.ReplayedDispatches -and $on) {
        Write-Host "  Direct mesh dispatches replayed from archive    $($entry.ReplayedDispatches) of $($entry.EligibleSingleGroup) eligible"
    }
    if ($profiled -and $on) {
        Write-Host "  Index pages    $($entry.PageStatus)"
        if ($entry.VerifiedLiveFirstGroups) {
            Write-Host "  Full pages matched    $($entry.FullPageMatches) of $($entry.VerifiedLiveFirstGroups) sampled live first groups"
        }
    }
    if ($entry.IndexMismatches -or $entry.CaptureErrors) { Write-Warning 'Mesh validation or capture failed. Review test26-replay.csv.' }
}
if (!$profiled -or !$on -or !$trusted -or $tileState -ne 'Read') { return }
$pairs=foreach ($scope in $scopes) {
    $n=$scope.Counts
    if (!$scope.PageValid -or !$n.verified) { continue }
    foreach ($id in $scope.Pairs.Keys) {
        $g=$scope.Pairs[$id]
        if ($g.Full -and (!$n.page_matches -or [int]$bank.Pages -eq 0)) { continue }
        [pscustomobject][ordered]@{
            Segment=$scope.Segment; Mesh=$g.Mesh; Pixel=$g.Pixel; SampleRows=$g.Rows; LiveEpochs=$g.Epochs.Count
            IndexMismatches=$g.Bad; VerifiedLiveFirstGroups=$g.Live; VerifiedFaces=$g.Faces
            DirectSingle=$g.Single; DirectMulti=$g.Multi; Indirect=$g.Indirect; SourceKeyPresent=$g.Sources
            FullPageMatches=$g.Full; FullPageFaces=$g.Matched; DirectSinglePageMatches=$g.SinglePages
            KeyedPageMatches=$g.SourcePages
            SampledFirstGroupPct=Get-StaticRate24 $g.Full $g.Live
            SampledFacePct=Get-StaticRate24 $g.Matched $g.Faces
            WholePairComputeMs=$scope.Timing[$id+'-compute']; WholePairRasterMs=$scope.Timing[$id+'-raster']
        }
    }
}
if ($pairs) { $pairs | Sort-Object Segment,FullPageMatches,VerifiedLiveFirstGroups,Mesh,Pixel -Descending |
    Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8 }
