# PresentMon 2.6 uses milliseconds. Aggregate actual frame intervals, not instantaneous FPS.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Csv,[Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
function Read-PatrickNumber($Value) {
    $x = 0.0
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, $inv, [ref]$x) -and
        -not [double]::IsInfinity($x) -and -not [double]::IsNaN($x)) { return $x }
}
$frames = @(foreach ($row in (Import-Csv -LiteralPath $Csv)) {
    if ($row.Application -ne 'vodka.exe') { continue }
    $t = Read-PatrickNumber $row.TimeInMs
    $dt = Read-PatrickNumber $row.MsBetweenPresents
    if ($null -eq $t -or $dt -le 0) { continue }
    [pscustomobject]@{Time=$t; Duration=$dt; Chain="$($row.ProcessID)/$($row.SwapChainAddress)"}
})
if ($frames.Count -lt 2) { throw 'Insufficient valid vodka.exe present intervals' }
$groups = @($frames | Group-Object Chain | Sort-Object Count -Descending)
$primary = @($groups[0].Group | Sort-Object Time)
$start = $primary[0].Time
$seconds = ($primary[-1].Time - $start) / 1000
function Measure-PatrickInterval($Name,$Records) {
    $times = [double[]]@($Records | ForEach-Object { $_.Duration })
    [array]::Sort($times)
    $n = $times.Length
    $sum = ($times | Measure-Object -Sum).Sum
    $onTime = @($times | Where-Object { $_ -le 50 }).Count
    [pscustomobject]@{
        Interval=$Name
        Frames=$n
        FPS=[math]::Round(1000 * $n / $sum,2)
        P95ms=[math]::Round($times[[int][math]::Ceiling(0.95*$n)-1],2)
        P99ms=[math]::Round($times[[int][math]::Ceiling(0.99*$n)-1],2)
        Within50msPercent=[math]::Round(100*$onTime/$n,2)
        Over100ms=@($times | Where-Object { $_ -gt 100 }).Count
    }
}
$clock = Join-Path $Output 'capture-clock.txt'
$route = (Test-Path $clock) -and (Select-String -Path $clock -Quiet -Pattern '^Route=True$')
$requested = if ($route) { 360 } else { 600 }
$windows = foreach ($group in ($primary | Group-Object { [math]::Floor(($_.Time-$start)/10000) })) {
    $sec = [int]$group.Name * 10
    $segment = 'Unlabelled'
    if ($route) {
        $segment = if ($sec -lt 120) {'Indoor'} elseif ($sec -lt 240) {'FreeRoam'} elseif ($sec -lt 360) {'Demanding'} else {'After'}
    }
    $w = Measure-PatrickInterval $segment $group.Group
    $w | Add-Member NoteProperty StartSecond $sec
    $span = $group.Group[-1].Time-$group.Group[0].Time
    $w | Add-Member NoteProperty ObservedMs ([math]::Round($span,1))
    $w | Add-Member NoteProperty Complete ($seconds -ge ($sec+9.5) -and $span -ge 9500)
    $w | Add-Member NoteProperty Within67msPercent ([math]::Round(100*@($group.Group | Where-Object { $_.Duration -le (1000/15) }).Count/$group.Count,2))
    $w
}
$windows | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $Output 'frame-windows.csv')
$total = Measure-PatrickInterval 'All' $primary
$minutes = $primary | Group-Object { [int][math]::Floor(($_.Time - $start)/60000) }
$summary = @($total) + @(foreach ($minute in $minutes) {
    Measure-PatrickInterval ("Minute " + (1 + [int]$minute.Name)) $minute.Group
})
$summary | Export-Csv -LiteralPath (Join-Path $Output 'frame-summary.csv') -Encoding UTF8 -NoTypeInformation
$summary | Format-Table -AutoSize | Out-Host
@(
    "PrimaryChain=$($groups[0].Name)"
    "OtherRowsExcluded=$($frames.Count - $primary.Count)"
    "PresentSpanSeconds=$([math]::Round($seconds,3))"
    "CaptureDurationValidated=$([math]::Abs($seconds-$requested) -le 1)"
    "AverageFPS=$($total.FPS)"
    "FramesWithin50msPercent=$($total.Within50msPercent)"
    "Result=$(if ([math]::Abs($seconds-$requested) -le 1) {'FULL_SPAN_REVIEW_ROUTE'} else {'PARTIAL_OR_DIFFERENT_DURATION'})"
) | Add-Content -LiteralPath (Join-Path $Output 'capture-validation.txt') -Encoding UTF8
