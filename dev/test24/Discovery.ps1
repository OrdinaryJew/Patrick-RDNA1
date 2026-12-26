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
$index=Join-Path $dir 'patrick-discovery24.index'
$summary=Join-Path $Output 'test24-discovery.csv'
$pairs=Join-Path $Output 'test24-discovery-pairs.csv'
foreach ($file in $summary,$pairs) {
    Assert-PlainPath $file
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
function Read-DiscoveryNote24([string]$Path) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 16384) { return }
    try { Get-Content -LiteralPath $Path -Raw | ConvertFrom-StringData } catch { return }
}
$meta=Read-DiscoveryNote24 "$Output\active-profile.txt"
if ($meta.Generation -ne '24' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -ne 'False' -or
    $meta.CaptureMode -cnotin 'Diagnostic','AMD Profile' -or $meta.Native -cnotmatch '\A[a-f0-9]{40}\z' -or
    $meta.CacheGeneration -cne (Split-Path $Cache -Leaf)) { return }
$receipt=Join-Path $Output 'test24-capture.csv'
$tiles=Join-Path $Output 'patrick-tiles23.txt'
foreach ($file in $index,$receipt,$tiles) { Assert-PlainPath $file }
if (![IO.Directory]::Exists($dir) -or ![IO.File]::Exists($tiles) -or [IO.FileInfo]::new($tiles).Length -gt 16MB -or
    ![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB) { return }
$drive=@(Import-Csv -LiteralPath $receipt)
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
if (!('Patrick.Test24.Discovery' -as [type])) { Add-Type -Path "$PSScriptRoot\Discovery.cs" -ErrorAction Stop }
[Patrick.Test24.Discovery]::Run($tiles,$index,$summary,$pairs,$meta.Native,$segment,$start.ToUnixTimeMilliseconds())
if ([IO.File]::Exists($summary)) {
    $stats=Import-Csv -LiteralPath $summary
    Write-Host "Patrick Assets    $($stats.VisibleSamples) live first groups over $($stats.VisibleSeconds) seconds with samples."
    if ($stats.Comparing -eq 'True') {
        Write-Host "  Previous drive matches    Triangle pattern $($stats.PriorShapeSamples)    Full first group and count $($stats.PriorBodySameGroups)"
        Write-Host '  These matches identify candidates. Check mesh dispatches bypassed for actual reuse.'
    } elseif ($stats.RejectedRows -eq '0' -and $stats.AtCap -eq 'False') {
        Write-Host '  No prior matching drive. Repeat this route in Diagnostic or AMD Profile for comparison.'
    }
    if ($stats.RejectedRows -ne '0' -or $stats.AtCap -eq 'True') {
        Write-Warning 'Discovery data incomplete. Keeping the previous drive for comparison.'
    }
}
