# Match elapsed route time and mesh demand only. Neither the achieved frame
# rate nor the number of optimized operations enters the matching rule.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$summary=Join-Path $Output 'test42-comparison.csv'
$detail=Join-Path $Output 'test42-pairs.csv'
foreach ($p in $summary,$detail) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
function Read-Comparison37([string]$Path) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le 1MB) {
        Import-Csv -LiteralPath $Path
    }
}
if (![IO.File]::Exists("$Output\active-profile.txt")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$arm=$meta.Stored42
if ($meta.Static41 -cne 'Candidate' -or $meta.SharedIndex42 -cne 'True') { return }
if (!$env:LOCALAPPDATA -or $meta.Generation -ne '42' -or $meta.Trial -ne 'PatrickUnified' -or
    $arm -cnotin 'Candidate','Control' -or $meta.Scene -ne 'Driving' -or $meta.CaptureMode -ne 'Clean' -or
    $meta.ManualSeconds -ne '180' -or $meta.ProfileGpu -ne 'False' -or $meta.CoarseGpu -ne 'False' -or
    $meta.Rgp -ne 'False' -or $meta.FrameGeneration -ne 'Off' -or $meta.PipelineReplay -ne 'Full' -or
    $meta.LayoutsEnabled -ne 'True' -or $meta.LocalReuseRequested -ne 'True' -or
    $meta.DirectVertexRequested -ne 'False' -or $meta.IndirectTrialRequested -ne 'True' -or
    $meta.Compute40 -cne 'Candidate' -or $meta.Rendering42 -cne 'Candidate' -or $meta.Compact40 -cne 'True' -or $meta.StoredReplay37 -ne 'True' -or
    $meta.FullRate -ne 'True' -or $meta.ShadowCuts -ne 'False' -or
    $meta.OptimizedComputeRequested -ne 'True' -or $meta.Proof35 -ne 'False') { return }
# Launch writes the archive and PC index identities after verifying both.
if ($meta.Native -notmatch '^[a-f0-9]{40}$' -or $meta.RuntimeHash -notmatch '^[a-f0-9]{64}$' -or
    $meta.CacheGeneration -cnotmatch '^local-[a-f0-9]{12}$' -or $meta.CachePrefix -notmatch '^[a-f0-9]{12}$' -or
    $meta.GeometryHash -notmatch '^[a-f0-9]{64}$' -or $meta.PCIndexHash -notmatch '^[a-f0-9]{64}$' -or
    $meta.PCIndexRows -notmatch '^\d{1,5}$' -or [int]$meta.PCIndexRows -gt 65536) { return }
$size=@(Read-Comparison37 "$Output\resolution.csv")
if ($size.Count -ne 1 -or $size[0].Matched -ne 'True' -or $size[0].FirstQueryPin -ne 'True' -or
    $size[0].FirstInternal -ne '1920x1080' -or $size[0].Output -ne '1920x1080' -or
    $size[0].Internal -ne '1920x1080') { return }
$receipt=@(Read-Comparison37 "$Output\test42-capture.csv")
# Preserve incomplete extra recordings in the stall report. Never select by FPS
# or silently choose between two valid route drives.
if (!$receipt.Count -or $receipt.Count -gt 16) { return }
$seen40=@{}
foreach ($record in $receipt) {
    if ($record.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z' -or
        $record.Mode -cne 'Clean' -or $record.BenchmarkEligible -cnotin 'True','False' -or
        $seen40.ContainsKey($record.Segment)) { return }
    $seen40[$record.Segment]=$true
}
$eligible40=@($receipt | Where-Object BenchmarkEligible -CEQ 'True')
if ($eligible40.Count -ne 1) { return }
$drive=$eligible40[0]
$id='^Manual[0-9]{1,6}-[0-9]{1,20}$'
if ($drive.Mode -ne 'Clean' -or $drive.ManualEnded -ne 'True' -or $drive.ManualComplete -ne 'True' -or
    $drive.BenchmarkEligible -ne 'True' -or $drive.Status -ne 'Complete' -or $drive.Segment -cnotmatch $id -or
    $drive.Rows -notmatch '^[1-9]\d{0,7}$') { return }
# An enabled option alone is insufficient. The matching manual window must
# contain sampled local commands in BOTH drives. Arm in history is Stored42.
$evidence=@(Read-Comparison37 "$Output\test42-replay-details.csv" | Where-Object Segment -CEQ $drive.Segment)
if ($evidence.Count -ne 1) { return }
$ev=$evidence[0]
function Test-Evidence37($Row,[string]$Expected) {
    if ($Row.Snapshot -cnotmatch '\A[0-9a-f]{16}\z' -or $Row.Snapshot -ceq '0000000000000000' -or
        $Row.Arm -cne $Expected -or $Row.TimingEligible -ne 'True' -or
        $Row.SessionInvalid -ne '0' -or $Row.UnexpectedSessionRows -ne '0') { return $false }
    foreach ($k in 'FullCommands','AttributeCommands','ReferenceCommands','BankRows') {
        if ($Row.$k -cnotmatch '\A(0|[1-9][0-9]{0,5})\z' -or [int]$Row.$k -ge 360000) { return $false }
    }
    $active=[int]$Row.FullCommands+[int]$Row.AttributeCommands
    return ($Row.BankMode -ceq 'Active' -and [int]$Row.BankRows -ge 1 -and [int]$Row.BankRows -le 2048 -and
            $active -gt 0 -and $active -lt 360000 -and $Row.ReferenceCommands -eq '0')

}
if (!(Test-Evidence37 $ev 'Candidate') -or $ev.Capture -cne 'Clean' -or $ev.CompleteLog -ne 'True' -or
    $ev.InvalidPayloads -ne '0' -or $ev.InvalidCommands -ne '0') { return }
$counts=@($ev.EvidenceByWindow -split ':')
if ($counts.Count -ne 18 -or @($counts | Where-Object { $_ -cnotmatch '\A(0|[1-9][0-9]{0,5})\z' }).Count -or
    ($counts | Measure-Object -Sum).Sum -ne ([int]$ev.FullCommands+[int]$ev.AttributeCommands+[int]$ev.ReferenceCommands)) { return }
$folder=Join-Path $Output $drive.Segment
$grid='^(0|[1-9]0|1[0-7]0)$'
$number='^\d{1,10}(\.\d{1,12})?$'
$load=@{}; $frames=@{}; $routes=@{}
# A recorded alternate command can execute zero draws. Retain its volume
# separately from observed successful one-group selections.
$builds40=0L; $measured40=$true; $offers=0L; $minimum=$null; $p99=$null; $late=$null; $stored=$null; $vertex=$null
$full=@(Read-Comparison37 "$folder\frame-summary.csv" | Where-Object Interval -CEQ All)
if ($full.Count -eq 1 -and $full[0].Frames -eq $drive.Rows -and
    $full[0].P99ms -match $number -and $full[0].AtLeast100ms -match '^\d{1,7}$') {
    $p99=$full[0].P99ms; $late=$full[0].AtLeast100ms
}
$gate=@(Read-Comparison37 "$Output\test42-gates.csv" | Where-Object Segment -ceq $drive.Segment)
# Promotion requires a paired nonempty StoredSkip command. Depth-only
# audits, live vertex shortcuts and late Full rows cannot supply this proof.
if ($gate.Count -ne 1) { return }
$w=$gate[0]
if ($w.Arm -cne 'Candidate' -or $w.StaticArm -cne $arm -or $w.Capture -cne 'Clean' -or
    $w.Evidence -cnotin 'Stored skip','Stored audit only','Direct vertex only','No confirmed skip' -or
    $w.ReceiptsPaired -cne 'True' -or $w.Requested -cne '1' -or $w.ResidentRows -cne $ev.BankRows -or
    $w.StoredCommandSkips -notmatch '^\d{1,6}$' -or $w.DirectVertexCommandSkips -notmatch '^\d{1,6}$' -or
    $w.StoredDispatchAudits -notmatch '^\d{1,6}$' -or $w.SampledStoredTriangles -notmatch '^\d{1,8}$') { return }
$verified=@(Read-Comparison37 "$Output\test42-static-evidence.csv" | Where-Object Segment -ceq $drive.Segment)
if ($verified.Count -ne 1 -or $verified[0].ReceiptsValid -cne 'True' -or $verified[0].StaticArm -cne $arm -or
    $verified[0].FullStored -cne $w.StoredCommandSkips -or $verified[0].StoredTriangleSlots -cne $w.SampledStoredTriangles) { return }
$stored=$w.StoredCommandSkips
$vertex=$w.DirectVertexCommandSkips
$indexedCount=$verified[0].IndexedWithLiveAttributes
$indexedBins=@($verified[0].IndexedByWindow -split ':')
if ($indexedCount -notmatch '^\d{1,6}$' -or [int]$indexedCount -gt [int]$vertex -or
    $indexedBins.Count -ne 18 -or
    @($indexedBins | Where-Object { $_ -notmatch '^\d{1,6}$' }).Count -or
    ($indexedBins | Measure-Object -Sum).Sum -ne [int]$indexedCount) { return }
$triangles=[long]$w.SampledStoredTriangles
if ([int]$stored -gt [int]$ev.FullCommands -or $triangles -lt [int]$stored -or $triangles -gt (128*[int]$stored)) { return }
if ([int]$w.StoredDispatchAudits -and $arm -cne 'Candidate') { return }
if ([int]$stored -gt 0 -and
    ($arm -cne 'Candidate' -or $w.StoredSkipObserved -cne 'True' -or $w.Evidence -cne 'Stored skip')) { return }
$early=@($w.StoredByWindow -split ':')
if ($early.Count -ne 18 -or @($early | Where-Object { $_ -cnotmatch '\A(0|[1-9][0-9]{0,5})\z' }).Count -or
    ($early | Measure-Object -Sum).Sum -ne [int]$stored) { return }
for ($j=0;$j -lt 18;$j++) { if ([int]$early[$j] -gt [int]$counts[$j]) { return } }
foreach ($table in 'workload','frame','bottleneck') {
    $rows=@(Read-Comparison37 "$folder\$table-windows.csv")
    if ($rows.Count -ne 18) { return }
    foreach ($row in $rows) {
        $second=if ($table -eq 'workload') { $row.Window } else { $row.StartSecond }
        if ($row.Complete -ne 'True' -or $second -notmatch $grid) { return }
        if ($table -eq 'workload') {
            if ($load.ContainsKey($second) -or $row.Presents -notmatch '^[1-9]\d{0,6}$' -or
                $row.mesh_items_per_frame -notmatch $number -or [double]$row.mesh_items_per_frame -le 0) { return }
            $load[$second]=$row.mesh_items_per_frame
        } elseif ($table -eq 'frame') {
            if ($frames.ContainsKey($second) -or $row.Frames -notmatch '^[1-9]\d{0,6}$' -or
                $row.MeanFrameMs -notmatch $number -or [double]$row.MeanFrameMs -le 0) { return }
            $frames[$second]=$row
        } else {
            if ($routes.ContainsKey($second) -or $row.render27_draws_delta -ne '0' -or
                $row.indirect32_recorded_delta -notmatch '^(0|[1-9]\d{0,11})$' -or
                $row.indirect32_conflict_delta -ne '0') { return }
            $offers+=[long]$row.indirect32_recorded_delta
            if ($row.pso_builds_delta -match '^\d{1,9}$') { $builds40+=[long]$row.pso_builds_delta }
            else { $measured40=$false }
            if ($row.MinHeadroomMiB -match '^-?\d{1,8}(\.\d{1,9})?$' -and
                ($null -eq $minimum -or [double]$row.MinHeadroomMiB -lt $minimum)) {
                $minimum=[double]$row.MinHeadroomMiB
            }
            $routes[$second]=$true
        }
    }
}
# Check shared compute selections for drift. The renderer experiment must
# never ascribe a difference from a changed compute program to stored draws.
$targets39='39f0e9aeb156a61c','8bbcbda6008eaa37','915ed81ea580a276','776d835da5ffa646','df11dcd012cd7382','8cb27ccf2d50c606','34fb51b8a0312e82','117143a278e9a631'
function Read-Bodies39([string]$Vector) {
    $map=@{}
    if ($Vector) {
        foreach ($token in $Vector.Split(':')) {
            if ($token -cnotmatch '\A([a-f0-9]{16})/([0-3])/([a-f0-9]{16})\z' -or $Matches[1] -cnotin $targets39) { return }
            $variant=$Matches[1]+'/'+$Matches[2]
            if ($map.ContainsKey($variant)) { return }
            $map[$variant]=$Matches[3]
        }
    }
    return $map
}
$health39=@(Read-Comparison37 "$Output\test42-kernel-health.csv")
$vector39=''
if ($health39.Count -eq 1 -and $health39[0].RuntimeStatus -ceq 'Observed') {
    $all41=@(Read-Comparison37 "$Output\test42-kernel-details.csv" | Where-Object {
        $_.Stage -ceq 'Compute' -and $_.Program -cin $targets39
    })
    $ambiguous=@($all41 | Where-Object { $_.Selected -cne 'True' -or $_.BothOutcomes -cne 'False' })
    $vector39=@($all41 | ForEach-Object { $_.Program+'/'+$_.Variant+'/'+$_.Body } | Sort-Object) -join ':'
    if ($ambiguous.Count -or $targets39[0] -cnotin $all41.Program -or $targets39[1] -cnotin $all41.Program -or
        $null -eq (Read-Bodies39 $vector39)) { $vector39='' }
}
$latest=@(foreach ($key in $load.Keys) {
    [pscustomobject][ordered]@{
        Native=$meta.Native; RuntimeHash=$meta.RuntimeHash; CacheGeneration=$meta.CacheGeneration
        CachePrefix=$meta.CachePrefix; GeometryHash=$meta.GeometryHash; PCIndexHash=$meta.PCIndexHash
        PCIndexRows=$meta.PCIndexRows; Segment=$drive.Segment; Arm=$arm; Rows=$drive.Rows
        PipelineBuilds=$(if ($measured40) { [string]$builds40 } else { 'Missing' })
        ExcludedCaptures=($receipt.Count-1)
        Bodies=$vector39; Offers=$offers; StoredSkips=$stored; VertexSkips=$vertex
        IndexedCount=$indexedCount; IndexedSamples=$indexedBins[[int]([int]$key/10)]
        StoredTriangles=$triangles; EarlySamples=$early[[int]([int]$key/10)]
        P99ms=$p99; AtLeast100ms=$late; MinHeadroomMiB=$minimum
        Snapshot=$ev.Snapshot; BankMode=$ev.BankMode; BankRows=$ev.BankRows
        TimingEligible=$ev.TimingEligible; SessionInvalid=$ev.SessionInvalid; UnexpectedSessionRows=$ev.UnexpectedSessionRows
        FullCommands=$ev.FullCommands; AttributeCommands=$ev.AttributeCommands; ReferenceCommands=$ev.ReferenceCommands
        Evidence=$counts[[int]([int]$key/10)]
        Window=$key; Demand=$load[$key]; MeanMs=$frames[$key].MeanFrameMs; Frames=$frames[$key].Frames
    }
})
if (($latest | Measure-Object Frames -Sum).Sum -ne [int]$drive.Rows) { return }

# Persist only a validated summary per arm under the existing Test42 root.
$home37=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test42'
if (![IO.Directory]::Exists($home37)) { return }
. "$PSScriptRoot\..\test1\Storage.ps1"
$history=Join-Path $home37 'comparison42.csv'
Assert-PlainPath $history
$other=if ($arm -eq 'Candidate') { 'Control' } else { 'Candidate' }
function Read-Opposite37 {
    $all=@(Read-Comparison37 $history)
    if ($all.Count -notin 18,36) { return }
    $prior=@($all | Where-Object Arm -CEQ $other)
    if ($prior.Count -ne 18) { return }
    if ($null -eq (Read-Bodies39 $prior[0].Bodies) -or $prior[0].BankRows -cne $ev.BankRows) { return }
    $seen=@{}; $total=0; $evidenceCount=0; $earlyCount=0; $indexedTotal=0
    foreach ($r in $prior) {
        foreach ($field in 'Native','RuntimeHash','CacheGeneration','CachePrefix','GeometryHash','PCIndexHash','PCIndexRows') {
            if ($r.$field -cne $meta.$field) { return }
        }
        if (!(Test-Evidence37 $r $other) -or $r.Snapshot -cne $ev.Snapshot -or
            $r.Evidence -cnotmatch '\A(0|[1-9][0-9]{0,5})\z') { return }
        if ($r.PipelineBuilds -cnotmatch '^(Missing|0|[1-9]\d{0,10})$' -or
            $r.ExcludedCaptures -notmatch '^([0-9]|1[0-5])$' -or $r.Offers -notmatch '^\d{1,14}$' -or
            $r.StoredSkips -notmatch '^\d{1,6}$' -or [int]$r.StoredSkips -gt [int]$r.FullCommands -or
            ($other -ceq 'Control' -and [int]$r.StoredSkips -ne 0) -or
            $r.IndexedCount -notmatch '^\d{1,6}$' -or $r.IndexedSamples -notmatch '^\d{1,6}$' -or
            [int]$r.IndexedCount -gt [int]$r.VertexSkips -or
            $r.EarlySamples -notmatch '^\d{1,6}$' -or [int]$r.EarlySamples -gt [int]$r.Evidence -or
            $r.StoredTriangles -notmatch '^\d{1,8}$' -or [int]$r.StoredTriangles -lt [int]$r.StoredSkips -or
            [int]$r.StoredTriangles -gt (128*[int]$r.StoredSkips) -or $r.VertexSkips -notmatch '^\d{1,6}$' -or
            ($r.P99ms -and $r.P99ms -notmatch $number) -or
            ($r.AtLeast100ms -and $r.AtLeast100ms -notmatch '^\d{1,7}$') -or
            ($r.MinHeadroomMiB -and $r.MinHeadroomMiB -notmatch '^-?\d{1,8}(\.\d{1,9})?$')) { return }
        foreach ($field in 'PipelineBuilds','ExcludedCaptures','Bodies','BankMode','BankRows','FullCommands','AttributeCommands','ReferenceCommands','Offers','StoredSkips','StoredTriangles','VertexSkips','IndexedCount','P99ms','AtLeast100ms','MinHeadroomMiB') {
            if ($r.$field -cne $prior[0].$field) { return }
        }
        $evidenceCount+=[int]$r.Evidence
        $earlyCount+=[int]$r.EarlySamples
        $indexedTotal+=[int]$r.IndexedSamples
        if ($r.Segment -cnotmatch $id -or $r.Segment -cne $prior[0].Segment -or $r.Segment -eq $drive.Segment -or
            $r.Rows -notmatch '^[1-9]\d{0,7}$' -or $r.Rows -ne $prior[0].Rows -or
            $r.Window -notmatch $grid -or $seen.ContainsKey($r.Window) -or $r.Frames -notmatch '^[1-9]\d{0,6}$' -or
            $r.Demand -notmatch $number -or [double]$r.Demand -le 0 -or
            $r.MeanMs -notmatch $number -or [double]$r.MeanMs -le 0) { return }
        $seen[$r.Window]=$true
        $total+=[int]$r.Frames
    }
    if ($indexedTotal -eq [int]$prior[0].IndexedCount -and $total -eq [int]$prior[0].Rows -and $earlyCount -eq [int]$prior[0].StoredSkips -and
        $evidenceCount -eq ([int]$prior[0].FullCommands+[int]$prior[0].AttributeCommands+[int]$prior[0].ReferenceCommands)) { $prior }
}
$priorRows=@(Read-Opposite37)
$temp=$history+'.'+[guid]::NewGuid().ToString('N')
$backup=$temp+'.old'
try {
    ($latest+$priorRows) | Export-Csv -LiteralPath $temp -NoTypeInformation -Encoding UTF8
    if ([IO.File]::Exists($history)) { [IO.File]::Replace($temp,$history,$backup) }
    else { [IO.File]::Move($temp,$history) }
} finally {
    [IO.File]::Delete($temp)
    [IO.File]::Delete($backup)
}
if ($priorRows.Count -ne 18) {
    Write-Host "Test 42    Saved $arm. Run the matching $other drive on the same route."
    return
}
$control=@{}; $candidate=@{}
foreach ($r in ($latest+$priorRows)) {
    if ($r.Arm -eq 'Control') { $control[$r.Window]=$r } else { $candidate[$r.Window]=$r }
}
$pairs=@(foreach ($i in 0..17) {
    $k=[string]($i*10)
    $a=$control[$k]; $b=$candidate[$k]
    $diff=([double]$b.Demand-[double]$a.Demand)/[double]$a.Demand
    if ([math]::Abs($diff) -gt (0.10+1e-12)) { continue }
    [pscustomobject][ordered]@{
        StartSecond=$k; ControlDemand=$a.Demand; CandidateDemand=$b.Demand
        CandidateLocalSamples=$b.Evidence; ControlLocalSamples=$a.Evidence
        CandidateIndexedWithLiveAttributes=$b.IndexedSamples; ControlIndexedWithLiveAttributes=$a.IndexedSamples
        CandidateStoredSkips=$b.EarlySamples; ControlStoredSkips=$a.EarlySamples
        DemandDeltaPct=[math]::Round(100*$diff,4)
        ControlMeanMs=$a.MeanMs; CandidateMeanMs=$b.MeanMs
        SavedMs=[math]::Round(([double]$a.MeanMs-[double]$b.MeanMs),6)
    }
})
# The 180-second drive includes unmatched traffic. Weight by recorded intervals
# so a slow window with fewer frames cannot inflate the full-drive comparison.
function Get-FullMean37([hashtable]$Windows) {
    $elapsed=0.0; $count=0L
    foreach ($item in $Windows.Values) {
        $elapsed+=[double]$item.MeanMs*[long]$item.Frames
        $count+=[long]$item.Frames
    }
    return ($elapsed/$count)
}
$fullA=Get-FullMean37 $control
$fullB=Get-FullMean37 $candidate
$old39=Read-Bodies39 $control['0'].Bodies
$new39=Read-Bodies39 $candidate['0'].Bodies
$shared39=@($old39.Keys | Where-Object { $new39.ContainsKey($_) })
$changed39=@($shared39 | Where-Object { $old39[$_] -cne $new39[$_] })
$changedPrograms39=@($changed39 | ForEach-Object { $_.Split('/')[0] } | Sort-Object -Unique)
$status39=if (!$shared39.Count) { 'No comparable runtime bodies' } elseif (!$changed39.Count) { 'Identical selected bodies' } else { 'Different selected bodies' }
Write-Host "Patrick Compute    $status39    $($changed39.Count)/$($shared39.Count) variants    $($changedPrograms39.Count)/8 programs"
$withSkips=@($pairs | Where-Object { [int]$_.CandidateStoredSkips -gt 0 })
$withIndex=@($pairs | Where-Object { [int]$_.CandidateIndexedWithLiveAttributes -gt 0 })
$equalCompute=($shared39.Count -gt 0 -and !$changed39.Count -and $old39.Count -eq $new39.Count -and $old39.Count -eq $shared39.Count)
$result=[ordered]@{
    ControlFullMs=[math]::Round($fullA,4); CandidateFullMs=[math]::Round($fullB,4)
    FullDriveDeltaMs=[math]::Round(($fullA-$fullB),4); Target10Ms='Insufficient matches'
    Snapshot=$ev.Snapshot; CandidateBankRows=$candidate['0'].BankRows
    FullCommands=$candidate['0'].FullCommands; AttributeCommands=$candidate['0'].AttributeCommands
    ControlBankRows=$control['0'].BankRows; ControlLocalCommands=([int]$control['0'].FullCommands+[int]$control['0'].AttributeCommands)
    ControlRecordedVertexOffers=$control['0'].Offers; ControlStoredSkips=$control['0'].StoredSkips; ControlVertexSkips=$control['0'].VertexSkips
    ComparedVariants=$shared39.Count; ChangedVariants=$changed39.Count; ChangedPrograms=$changedPrograms39.Count
    CandidatePipelineBuilds=$candidate['0'].PipelineBuilds; ControlPipelineBuilds=$control['0'].PipelineBuilds
    AdditionalExcludedCaptures=([int]$candidate['0'].ExcludedCaptures+[int]$control['0'].ExcludedCaptures)
    ComputeEvidence=$status39; SkipReport='test42-gates.csv'
    RecordedVertexOffers=$candidate['0'].Offers
    SampledStoredSkips=$candidate['0'].StoredSkips; SampledVertexSkips=$candidate['0'].VertexSkips
    SampledStoredTriangles=$candidate['0'].StoredTriangles; MatchedWindowsWithStoredSkips=$withSkips.Count
    ControlIndexedWithLiveAttributes=$control['0'].IndexedCount
    SampledIndexedWithLiveAttributes=$candidate['0'].IndexedCount; MatchedWindowsWithIndex=$withIndex.Count
    MatchedIndexedSamples=if ($withIndex.Count) { ($withIndex | Measure-Object CandidateIndexedWithLiveAttributes -Sum).Sum } else { 0 }
    ObservedRouteDeltaMs=if ($equalCompute -and $pairs.Count -ge 9 -and ($withSkips.Count -or $withIndex.Count) -and
        $candidate['0'].PipelineBuilds -eq '0' -and $control['0'].PipelineBuilds -eq '0') {
        [math]::Round(($pairs | Measure-Object SavedMs -Average).Average,4)
    } else { $null }
    MatchedStoredSkips=if ($withSkips.Count) { ($withSkips | Measure-Object CandidateStoredSkips -Sum).Sum } else { 0 }
    ComputeSelectionsEqual=$equalCompute; ComparisonReady=$false
    CandidateP99ms=$candidate['0'].P99ms; ControlP99ms=$control['0'].P99ms
    CandidateAtLeast100ms=$candidate['0'].AtLeast100ms; ControlAtLeast100ms=$control['0'].AtLeast100ms
    CandidateMinHeadroomMiB=$candidate['0'].MinHeadroomMiB; ControlMinHeadroomMiB=$control['0'].MinHeadroomMiB
    CandidateSegment=$candidate['0'].Segment; ControlSegment=$control['0'].Segment
    MatchedWindows=$pairs.Count; TotalWindows=18; CoveragePct=[math]::Round(100.0*$pairs.Count/18,2)
    MeanSavedMs=$null; MedianSavedMs=$null; FasterCandidateWindows=$null
    Scope='Control minus Candidate. Full drive includes all frames. Equal weight per matched 10-second window within 10% of control mesh items per frame. Traffic and scenery uncontrolled. Net elapsed time includes lookup, validation and sampling overhead. The early stored substitution is the sole treatment. Both arms keep the same compiler, late matching, input pages, index path and bank. Command receipts count samples, with no inference about road identity or pixel coverage.'
}
if ($pairs.Count -and (($pairs | Measure-Object CandidateLocalSamples -Sum).Sum -eq 0 -or
        ($pairs | Measure-Object ControlLocalSamples -Sum).Sum -eq 0)) {
    Write-Warning 'Missing local command samples in the matched windows. No matched timing estimate.'
    $result.Target10Ms='Missing matched command evidence'
} elseif ($pairs.Count -and !$withSkips.Count) {
    $pairs | Export-Csv -LiteralPath $detail -NoTypeInformation -Encoding UTF8
    $result.Target10Ms='No sampled stored bypass in matched windows'
    Write-Warning 'No early stored command was verified in a matched interval. Full-drive timings are descriptive only.'
} elseif ($pairs.Count) {
    $pairs | Export-Csv -LiteralPath $detail -NoTypeInformation -Encoding UTF8
    $values=@($pairs | ForEach-Object { [double]$_.SavedMs } | Sort-Object)
    $mid=[int][math]::Floor($values.Count/2)
    $matchedMean=($values | Measure-Object -Average).Average
    $result.MeanSavedMs=[math]::Round($matchedMean,4)
    if (!$equalCompute) { $result.Target10Ms='Shared compute selections unverified' }
    elseif ($result.CandidatePipelineBuilds -eq 'Missing' -or $result.ControlPipelineBuilds -eq 'Missing') {
        $result.Target10Ms='Pipeline counts unavailable'
    } elseif ([long]$result.CandidatePipelineBuilds -or [long]$result.ControlPipelineBuilds) {
        $result.Target10Ms='Pipeline work observed. Repeat warm.'
    } elseif ($pairs.Count -ge 9) {
        $result.ComparisonReady=$true
        $result.Target10Ms=if (($fullA-$fullB) -ge 10 -and $matchedMean -ge 10) {
            'Reached on both means. Repeat and check visuals.'
        } elseif (($fullA-$fullB) -ge 10 -or $matchedMean -ge 10) {
            'Only one mean reached 10 ms. Repeat.'
        } else { 'Below 10 ms' }
    }
    $result.MedianSavedMs=[math]::Round(($values[$mid]+$values[$values.Count-1-$mid])/2.0,4)
    $result.FasterCandidateWindows=@($values | Where-Object { $_ -gt 0 }).Count
    Write-Host "Test 42 stored substitution trial    $($pairs.Count)/18 windows    Control minus Candidate    Mean $($result.MeanSavedMs) ms    Median $($result.MedianSavedMs) ms"
}
Write-Host "Full drive    Control $($result.ControlFullMs) ms    Candidate $($result.CandidateFullMs) ms    Difference $($result.FullDriveDeltaMs) ms"
Write-Host "Stored skips in matched intervals    $($result.MatchedStoredSkips) across $($result.MatchedWindowsWithStoredSkips) windows"
Write-Host "Indexed selections with live attributes in matched intervals    $($result.MatchedIndexedSamples) across $($withIndex.Count) windows"
if ($null -ne $result.ObservedRouteDeltaMs -and !$withSkips.Count) {
    Write-Host "Matched drive difference    $($result.ObservedRouteDeltaMs) ms    Indexed selections observed. Full stored savings unproven."
}
Write-Host "10 ms target    $($result.Target10Ms)"
if ($pairs.Count -lt 9) { Write-Warning 'Few comparable workloads. Repeat both drives along the same route.' }
[pscustomobject]$result | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
