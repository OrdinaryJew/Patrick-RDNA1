# Same-draw, same-session evidence only. A stable subset cannot authorize
# replay. Do not copy the private input or geometry banks into reports.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$coverage=Join-Path $Output 'test61-source-context.csv'
$comparisons=Join-Path $Output 'test61-source-sets.csv'
$blocks=Join-Path $Output 'test61-source-blocks.csv'
foreach ($f in $coverage,$comparisons,$blocks) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
$profile=Join-Path $Output 'active-profile.txt'
$receipt=Join-Path $Output 'test61-capture.csv'
if (![IO.File]::Exists($profile) -or ![IO.File]::Exists($receipt) -or
    [IO.FileInfo]::new($receipt).Length -gt 1MB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '61' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
foreach ($tag in 'indirect27','input27','gpu31','gpu32','source37') {
    if (![IO.File]::Exists((Join-Path $Output "patrick-$tag.txt"))) { return }
}
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test61.Source37' -as [type])) { Add-Type -Path "$PSScriptRoot\Source37.cs" -ErrorAction Stop }
$a=[Collections.Generic.List[string]]::new()
$b=[Collections.Generic.List[string]]::new()
$c=[Collections.Generic.List[string]]::new()
$a.Add([Patrick.Test61.Source37]::CoverageHeader)
$b.Add([Patrick.Test61.Source37]::CompareHeader)
$c.Add([Patrick.Test61.Source37]::LaneHeader)
foreach ($d in $drives) {
    $segment=$d.Segment
    if ($segment -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $d.Mode -cne 'Diagnostic' -or
        $d.Status -cne 'Complete' -or $d.BenchmarkEligible -ne 'True' -or $d.ManualComplete -ne 'True' -or
        @($drives | Where-Object Segment -CEQ $segment).Count -ne 1) { continue }
    $path=Join-Path $Output "$segment\capture-clock.txt"
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64KB) { continue }
    try {
        $clock=Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
        if ($clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or
            $clock.Scene -cne $segment.Split('-')[0]) { continue }
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
        if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
        $summary=[Patrick.Test61.Source37]::Run($Output,$start.ToUnixTimeMilliseconds())
        if (!$summary) { continue }
        $a.Add($segment+','+$summary.Coverage)
        foreach ($row in $summary.Comparisons) { $b.Add($segment+','+$row) }
        foreach ($row in $summary.Blocks) { $c.Add($segment+','+$row) }
    } catch {
        Write-Warning 'Missing or inconsistent indirect source evidence. No comparison for this drive.'
    }
}
if ($a.Count -gt 1) {
    [IO.File]::WriteAllLines($coverage,$a.ToArray())
    [IO.File]::WriteAllLines($comparisons,$b.ToArray())
    [IO.File]::WriteAllLines($blocks,$c.ToArray())
    foreach ($r in (Import-Csv -LiteralPath $coverage)) {
        Write-Host "Patrick source survey    $($r.Segment)    Five views $($r.FiveViews)    Including wide views $($r.FiveWithWide40)    Visible single groups $($r.ExactSingleVisible)"
    }
}
