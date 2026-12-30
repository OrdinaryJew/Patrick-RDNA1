# Only complete profiled manual drives can rotate this diagnostic history.
# The renderer and the geometry compiler do not consume it.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache,[Parameter(Mandatory)][string]$Output,[string]$RanksPath)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
if (!(Get-Command Assert-PlainPath -CommandType Function -ErrorAction SilentlyContinue)) {
    . "$PSScriptRoot\..\test1\Storage.ps1"
}
if (![IO.Path]::IsPathRooted($Cache) -or ![IO.Path]::IsPathRooted($Output) -or
    (Split-Path $Cache -Leaf) -cnotmatch '\Alocal-[a-f0-9]{12}\z') { return }
$dir=Join-Path $Cache 'PatrickGeometry24'
$index=Join-Path $dir 'patrick-discovery58.index'
$legacy=Join-Path $dir 'patrick-discovery57.index'
$summary=Join-Path $Output 'test58-discovery.csv'
$pairs=Join-Path $Output 'test58-discovery-pairs.csv'
$opportunities=Join-Path $Output 'test58-candidates.csv'
$reuse=Join-Path $Output 'test58-reuse.csv'
$capacity=Join-Path $Output 'test58-capacity.csv'
if ($RanksPath) { Assert-PlainPath $RanksPath }
foreach ($file in $summary,$pairs,$opportunities,$reuse,$capacity) {
    Assert-PlainPath $file
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
function Read-DiscoveryNote24([string]$Path) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 16384) { return }
    try { Get-Content -LiteralPath $Path -Raw | ConvertFrom-StringData } catch { return }
}
$meta=Read-DiscoveryNote24 "$Output\active-profile.txt"
if ($meta.Generation -ne '58' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -ne 'False' -or
    $meta.CaptureMode -cnotin 'Diagnostic','AMD Profile' -or $meta.Native -cnotmatch '\A[a-f0-9]{40}\z' -or
    $meta.CacheGeneration -cne (Split-Path $Cache -Leaf)) { return }
$receipt=Join-Path $Output 'test58-capture.csv'
$tiles=Join-Path $Output 'patrick-tiles23.txt'
foreach ($file in $index,$legacy,$receipt,$tiles) { Assert-PlainPath $file }
if (![IO.Directory]::Exists($dir) -or ![IO.File]::Exists($tiles) -or [IO.FileInfo]::new($tiles).Length -gt 16MB -or
    ![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB) { return }
$all=@(Import-Csv -LiteralPath $receipt)
if (!$all.Count -or $all.Count -gt 24) { return }
function Invoke-Study25($item,$summary,$pairs) {
    $drive=@($item)
if ($drive.Count -ne 1 -or $drive[0].ManualComplete -ne 'True' -or $drive[0].BenchmarkEligible -ne 'True' -or
    $drive[0].Status -cne 'Complete' -or $drive[0].Mode -cne $meta.CaptureMode -or
    $drive[0].Segment -cnotmatch '\A(Manual[0-9]{1,6})-[1-9][0-9]{0,19}\z') { return }
$scene=$Matches[1]
$segment=$drive[0].Segment
$clock=Read-DiscoveryNote24 "$Output\$segment\capture-clock.txt"
if ($clock.Scene -cne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180') { return }
$utc='\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]{1,7})?(?:Z|\+00:00)\z'
if ($clock.CaptureStartUTC -cnotmatch $utc -or $clock.CaptureEndUTC -cnotmatch $utc) { return }
try {
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$culture)
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$culture)
} catch { return }
if (($end-$start).Ticks -ne [timespan]::FromSeconds(180).Ticks) { return }
if (!('Patrick.Test58.Discovery' -as [type])) { Add-Type -Path "$PSScriptRoot\Discovery.cs" -ErrorAction Stop }
[Patrick.Test58.Discovery]::Run($tiles,$index,$summary,$pairs,$meta.Native,$segment,$start.ToUnixTimeMilliseconds(),$RanksPath,$legacy)
if ([IO.File]::Exists($summary)) {
    $stats=Import-Csv -LiteralPath $summary
    Write-Host "Patrick Assets    $($stats.VisibleSamples) live first groups over $($stats.VisibleSeconds) seconds with samples."
    if ($stats.Comparing -eq 'True') {
        Write-Host "  Previous drive matches    Triangle pattern $($stats.PriorShapeSamples)    Full first group and count $($stats.PriorBodySameGroups)"
        Write-Host '  These matches identify candidates. Check mesh dispatches bypassed for actual reuse.'
    } elseif ($stats.RejectedRows -eq '0' -and $stats.AtCap -eq 'False') {
        Write-Host '  No matching prior drive. The current Diagnostic ZIP is sufficient for Test 58.'
    }
    if ($stats.RejectedRows -ne '0' -or $stats.AtCap -eq 'True') {
        Write-Warning 'Discovery data incomplete. Keeping the previous drive for comparison.'
    }
}

}
# Separate capture clocks, one private history. An invalid manual segment
# cannot disqualify valid adjacent segments or substitute for a control.
$totals=@()
$ranked=@()
$studies=@()
$curves=@()
foreach ($item in $all) {
    if ($item.Segment -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or
        @($all | Where-Object Segment -CEQ $item.Segment).Count -ne 1) { continue }
    $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
    try {
        Invoke-Study25 $item "$tmp.csv" "$tmp.pairs"
        if ([IO.File]::Exists("$tmp.csv") -and [IO.File]::Exists("$tmp.pairs")) {
            $totals+=@(Import-Csv -LiteralPath "$tmp.csv")
            $ranked+=@(Import-Csv -LiteralPath "$tmp.pairs")
            if ([IO.File]::Exists("$tmp.csv.reuse") -and [IO.File]::Exists("$tmp.csv.capacity")) {
                $studies+=@(Import-Csv -LiteralPath "$tmp.csv.reuse")
                $curves+=@(Import-Csv -LiteralPath "$tmp.csv.capacity")
            }
        }
    } finally {
        foreach ($file in "$tmp.csv","$tmp.pairs","$tmp.csv.reuse","$tmp.csv.capacity") { [IO.File]::Delete($file) }
    }
}
if (!$totals -or !$ranked) { return }
$totals | Export-Csv $summary -NoTypeInformation -Encoding UTF8
$ranked | Export-Csv $pairs -NoTypeInformation -Encoding UTF8
if ($curves.Count) {
    $curves | Export-Csv -LiteralPath $capacity -NoTypeInformation -Encoding UTF8
    $studies | Export-Csv -LiteralPath $reuse -NoTypeInformation -Encoding UTF8
    foreach ($c in $curves) {
        if ($c.Scope -ne 'IndirectSingle') { continue }
        Write-Host "  Single-group indirect samples    $($c.Samples)    First-half patterns seen again in second half    $($c.Last90PatternSeenFirst90)/$($c.Last90Samples)"
        if ([int]$c.ArchiveChecked -gt 0) {
            Write-Host "  Index patterns in launch archive    $($c.InLaunchArchive)/$($c.ArchiveChecked) checked    Top 2    $($c.WithinTop2)    Top 32768    $($c.WithinTop32768)"
            Write-Host "  Live pattern matches beyond the first two    $($c.ObservedMatchesBeyondTop2)    Distinct matched patterns    $($c.DistinctMatchedRanks)"
            if ([int]$c.IndirectSingleR16Checked -gt 0) {
                Write-Host "  Single indirect R16    Reachable patterns in samples    $($c.LookupReachable)/$($c.IndirectSingleR16Checked)    Observed matches among those    $($c.ReachableObservedMatches)"
                Write-Host "  Lookup model    Probe limit    $($c.LookupProbeLimit)    Earlier conflicting pattern    $($c.LookupShadowed)"
            }
            if ([int]$c.ObservedMatchesOutsideArchive -gt 0) {
                Write-Warning 'Live pattern matches missing from the launch archive. Review rank alignment before comparison.'
            }
        } else { Write-Warning 'No exact archive comparison available. See test58-capacity.csv for pattern recurrence.' }
        if ($c.Comparing -eq 'True') {
            Write-Host "  Full first-group contents seen on previous drive    $($c.PriorSameBody)/$($c.CompleteFirstBodies)"
        }
        Write-Host '  Pattern coverage alone cannot skip vertex processing. See the actual dispatch counter below.'
    }
}
# Match by shader pair AND manual segment. Whole-pair timings are context
# only. Never multiply a first-group sample ratio by a dispatch time.
$times=@{}
$timingFile=Join-Path $Output 'test58-pages.csv'
Assert-PlainPath $timingFile
if ([IO.File]::Exists($timingFile) -and [IO.FileInfo]::new($timingFile).Length -le 16MB) {
    foreach ($page in (Import-Csv -LiteralPath $timingFile)) {
        $id=$page.Segment+'/'+$page.Mesh+'/'+$page.Pixel
        if ($times.ContainsKey($id)) { $times[$id]=$null } else { $times[$id]=$page }
    }
}
$leads=foreach ($row in $ranked) {
    $id=$row.Segment+'/'+$row.Mesh+'/'+$row.Pixel
    $cost=$times[$id]
    $reason=if ([long]$row.PriorBodySingleIndirect) { 'Inspect argument producers and every resource version' }
        elseif ([long]$row.PriorBodySingleDirect) { 'Check direct replay key exclusions' }
        elseif ([long]$row.PriorBodySameGroups) { 'Need remaining groups and live input validation' }
        elseif ([long]$row.PriorShapeSamples) { 'Repeated pattern only. Inspect body and group count' }
        else { 'No repeat established' }
    [pscustomobject]@{
        Segment=$row.Segment; Mesh=$row.Mesh; Pixel=$row.Pixel; Investigation=$reason
        WholePairComputeMs=$cost.WholePairComputeMs; WholePairRasterMs=$cost.WholePairRasterMs
        IndirectSingle=$row.IndirectSingle; IndirectSinglePatternMatches=$row.IndirectSinglePatternMatches
        PriorBodySingleIndirect=$row.PriorBodySingleIndirect; PriorBodySingleDirect=$row.PriorBodySingleDirect
        PriorShapeSamples=$row.PriorShapeSamples; PriorBodySameGroups=$row.PriorBodySameGroups
        SampledFirstGroups=$row.VisibleSamples; AuthorizesReplay=$false
    }
}
$leads | Sort-Object @{Expression={[double]$_.WholePairComputeMs};Descending=$true},Segment,Mesh,Pixel |
    Export-Csv -LiteralPath $opportunities -NoTypeInformation -Encoding UTF8
