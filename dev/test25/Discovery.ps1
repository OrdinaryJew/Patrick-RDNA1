# Only complete profiled manual drives can rotate this diagnostic history.
# The renderer and the geometry compiler do not consume it.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
if (!(Get-Command Assert-PlainPath -CommandType Function -ErrorAction SilentlyContinue)) {
    . "$PSScriptRoot\..\test1\Storage.ps1"
}
if (![IO.Path]::IsPathRooted($Cache) -or ![IO.Path]::IsPathRooted($Output) -or
    (Split-Path $Cache -Leaf) -cnotmatch '\Alocal-[a-f0-9]{12}\z') { return }
$dir=Join-Path $Cache 'PatrickGeometry24'
$index=Join-Path $dir 'patrick-discovery25.index'
$summary=Join-Path $Output 'test25-discovery.csv'
$pairs=Join-Path $Output 'test25-discovery-pairs.csv'
$opportunities=Join-Path $Output 'test25-candidates.csv'
foreach ($file in $summary,$pairs,$opportunities) {
    Assert-PlainPath $file
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
function Read-DiscoveryNote24([string]$Path) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 16384) { return }
    try { Get-Content -LiteralPath $Path -Raw | ConvertFrom-StringData } catch { return }
}
$meta=Read-DiscoveryNote24 "$Output\active-profile.txt"
if ($meta.Generation -ne '25' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -ne 'False' -or
    $meta.CaptureMode -cnotin 'Diagnostic','AMD Profile' -or $meta.Native -cnotmatch '\A[a-f0-9]{40}\z' -or
    $meta.CacheGeneration -cne (Split-Path $Cache -Leaf)) { return }
$receipt=Join-Path $Output 'test25-capture.csv'
$tiles=Join-Path $Output 'patrick-tiles23.txt'
foreach ($file in $index,$receipt,$tiles) { Assert-PlainPath $file }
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
if (!('Patrick.Test25.Discovery' -as [type])) { Add-Type -Path "$PSScriptRoot\Discovery.cs" -ErrorAction Stop }
[Patrick.Test25.Discovery]::Run($tiles,$index,$summary,$pairs,$meta.Native,$segment,$start.ToUnixTimeMilliseconds())
if ([IO.File]::Exists($summary)) {
    $stats=Import-Csv -LiteralPath $summary
    Write-Host "Patrick Assets    $($stats.VisibleSamples) live first groups over $($stats.VisibleSeconds) seconds with samples."
    if ($stats.Comparing -eq 'True') {
        Write-Host "  Previous drive matches    Triangle pattern $($stats.PriorShapeSamples)    Full first group and count $($stats.PriorBodySameGroups)"
        Write-Host '  These matches identify candidates. Check mesh dispatches bypassed for actual reuse.'
    } elseif ($stats.RejectedRows -eq '0' -and $stats.AtCap -eq 'False') {
        Write-Host '  No prior matching drive. Repeat this route in Diagnostic for comparison.'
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
foreach ($item in $all) {
    if ($item.Segment -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or
        @($all | Where-Object Segment -CEQ $item.Segment).Count -ne 1) { continue }
    $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
    try {
        Invoke-Study25 $item "$tmp.csv" "$tmp.pairs"
        if ([IO.File]::Exists("$tmp.csv") -and [IO.File]::Exists("$tmp.pairs")) {
            $totals+=@(Import-Csv -LiteralPath "$tmp.csv")
            $ranked+=@(Import-Csv -LiteralPath "$tmp.pairs")
        }
    } finally { [IO.File]::Delete("$tmp.csv"); [IO.File]::Delete("$tmp.pairs") }
}
if (!$totals -or !$ranked) { return }
$totals | Export-Csv $summary -NoTypeInformation -Encoding UTF8
$ranked | Export-Csv $pairs -NoTypeInformation -Encoding UTF8
# Match by shader pair AND manual segment. Whole-pair timings are context
# only. Never multiply a first-group sample ratio by a dispatch time.
$times=@{}
$timingFile=Join-Path $Output 'test25-pages.csv'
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
        elseif ([long]$row.PriorShapeSamples) { 'Changing body. Reuse triangle connectivity only' }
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
