# PresentMon 2.6 uses milliseconds. Aggregate actual frame intervals, not instantaneous FPS.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Csv,[Parameter(Mandatory=$true)][string]$Output,
    [ValidateSet('PatrickRuntime.exe','larp.exe')][string]$Application = 'PatrickRuntime.exe')
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
function Read-PatrickNumber($Value) {
    $x = 0.0
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, $inv, [ref]$x) -and
        -not [double]::IsInfinity($x) -and -not [double]::IsNaN($x)) { return $x }
}
$frames = @(foreach ($row in (Import-Csv -LiteralPath $Csv)) {
    if ($row.Application -ne $Application) { continue }
    $t = Read-PatrickNumber $row.TimeInMs
    $dt = Read-PatrickNumber $row.MsBetweenPresents
    if ($null -eq $t -or $dt -le 0) { continue }
    $busy = if ($row.PSObject.Properties['MsGPUBusy']) { Read-PatrickNumber $row.MsGPUBusy }
    $api = if ($row.PSObject.Properties['MsInPresentAPI']) { Read-PatrickNumber $row.MsInPresentAPI }
    $display = Read-PatrickNumber $row.MsBetweenDisplayChange
    $lag = Read-PatrickNumber $row.MsUntilDisplayed
    [pscustomobject]@{UntilDisplay=$lag;Display=$display;Gpu=$busy;Api=$api;Time=$t; Duration=$dt; Chain="$($row.ProcessID)/$($row.SwapChainAddress)"}
})
if ($frames.Count -lt 2) { throw "Insufficient valid $Application present intervals" }
$groups = @($frames | Group-Object Chain | Sort-Object Count -Descending)
$primary = @($groups[0].Group | Sort-Object Time)
if ($primary.Count -lt 2) { Write-Warning 'No common swap chain for the requested interval.'; return }
$start = $primary[0].Time
$seconds = ($primary[-1].Time - $start) / 1000
function Measure-PatrickInterval($Name,$Records) {
    $times = [double[]]@($Records | ForEach-Object { $_.Duration })
    [array]::Sort($times)
    $n = $times.Length
    $sum = ($times | Measure-Object -Sum).Sum
    $slowCount = [int][math]::Ceiling(0.01 * $n)
    $slowMs = 0.0
    for ($j = $n - $slowCount; $j -lt $n; $j++) { $slowMs += $times[$j] }
    $wall = $Records[-1].Time - $Records[0].Time + $Records[0].Duration
    $gpu = @($Records | Where-Object { $null -ne $_.Gpu })
    $api = @($Records | Where-Object { $null -ne $_.Api })
    # Back-buffer count affects the spacing of Present calls. Score the
    # separate display clock too, without treating NA/dropped rows as zero.
    $displayTimes = [double[]]@($Records | ForEach-Object { if ($_.Display -gt 0) { $_.Display } })
    [array]::Sort($displayTimes)
    $shown = $displayTimes.Length
    # A third back buffer can move the wait from the Present API to the queue.
    # This interval starts with Present, not controller input.
    $queue = [double[]]@($Records | ForEach-Object {
        if ($null -ne $_.UntilDisplay -and $_.UntilDisplay -ge 0) { $_.UntilDisplay }
    })
    [array]::Sort($queue)
    $onTime = @($times | Where-Object { $_ -le 50 }).Count
    [pscustomobject]@{
        Interval=$Name
        Frames=$n
        FPS=[math]::Round(1000 * $n / [math]::Max([double]$wall,[double]$sum),2)
        MissingMs=[math]::Round([math]::Max(0.0,($wall-$sum)),2)
        GpuBusyPct=$(if ($gpu.Count -eq $n) { [math]::Round(100*($gpu | Measure-Object Gpu -Sum).Sum/$sum,2) })
        MeanGpuBusyMs=$(if ($gpu.Count -eq $n) { [math]::Round(($gpu | Measure-Object Gpu -Average).Average,2) })
        PresentWithin30FpsBudgetPct=[math]::Round(100.0*@($times | Where-Object { $_ -le (1000.0/30) }).Count/$n,2)
        UntilDisplayedSamples=$queue.Length
        MeanUntilDisplayedMs=$(if ($queue.Length) { [math]::Round(($queue | Measure-Object -Average).Average,2) })
        P95UntilDisplayedMs=$(if ($queue.Length) { [math]::Round($queue[[int][math]::Ceiling(0.95*$queue.Length)-1],2) })
        DisplayIntervals=$shown
        DisplayP99ms=$(if ($shown) { [math]::Round($displayTimes[[int][math]::Ceiling(0.99*$shown)-1],2) })
        DisplayOver100ms=$(if ($shown) { @($displayTimes | Where-Object { $_ -gt 100 }).Count })
        DisplayWithin30FpsBudgetPct=$(if ($shown) { [math]::Round(100.0*@($displayTimes | Where-Object { $_ -le (1000.0/30) }).Count/$shown,2) })
        MeanPresentMs=$(if ($api.Count -eq $n) { [math]::Round(($api | Measure-Object Api -Average).Average,2) })
        P95ms=[math]::Round($times[[int][math]::Ceiling(0.95*$n)-1],2)
        SlowestOnePctFPS=$(if ($slowMs -gt 0) { [math]::Round(1000.0 * $slowCount / $slowMs,2) })
        P99ms=[math]::Round($times[[int][math]::Ceiling(0.99*$n)-1],2)
        MeanWithin60=($sum -le (60.0*$n))
        MeanFrameMs=[math]::Round($sum/$n,4)
        PeakFrameMs=[math]::Round($times[-1],6)
        PeakBelow80ms=($times[-1] -lt 80)
        PeakBelow100ms=($times[-1] -lt 100)
        AtLeast80ms=@($times | Where-Object { $_ -ge 80 }).Count
        AtLeast100ms=@($times | Where-Object { $_ -ge 100 }).Count
        Over60ms=@($times | Where-Object { $_ -gt 60 }).Count
        Within60msPct=[math]::Round(100*@($times | Where-Object { $_ -le 60 }).Count/$n,3)
        Within50msPercent=[math]::Round(100*$onTime/$n,2)
        Over100ms=@($times | Where-Object { $_ -gt 100 }).Count
    }
}
$clock = Join-Path $Output 'capture-clock.txt'
$coverage = Get-Content -LiteralPath $clock
$verified = $coverage -contains 'RecorderOK=True'
$closed = $coverage -contains 'MarkerOK=True'
$requested = 0
$scene = ''
foreach ($item in $coverage) {
    if ($item -match '^Scene=(Opening|Manual[0-9]+)$') { $scene = $Matches[1] }
    if ($item -match '^RequestedSeconds=(\d+)$') { $requested = [int]$Matches[1] }
}
if (!$scene -or $requested -notin 180,480) { throw 'Unrecognized Patrick segment.' }
$windows = foreach ($group in ($primary | Group-Object { [math]::Floor(($_.Time-$start)/10000) })) {
    $sec = [int]$group.Name * 10
    $w = Measure-PatrickInterval $scene $group.Group
    $w | Add-Member NoteProperty LabelSource $(if ($scene -eq 'Opening') {'AutomaticOpening'} else {'Manual'})
    $w | Add-Member NoteProperty StartSecond $sec
    $w | Add-Member NoteProperty FirstPresentMs $start
    $span = $group.Group[-1].Time-$group.Group[0].Time
    $w | Add-Member NoteProperty ObservedMs ([math]::Round($span,1))
    $w | Add-Member NoteProperty Complete ($seconds -ge ($sec+9.5) -and $span -ge 9500)
    $w | Add-Member NoteProperty Within67msPercent ([math]::Round(100*@($group.Group | Where-Object { $_.Duration -le (1000/15) }).Count/$group.Count,2))
    $w
}
$windows | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $Output 'frame-windows.csv')
$total = Measure-PatrickInterval 'All' $primary
# Count all presents in each observed whole second. Empty bins are
# real gaps. Never report an isolated reciprocal frame time as peak FPS.
$bins = [int[]]::new([int][math]::Floor($seconds))
foreach ($frame in $primary) {
    $i = [int][math]::Floor(($frame.Time-$start)/1000)
    if ($i -lt $bins.Length) { $bins[$i]++ }
}
if ($bins.Length) {
    $timeline = for ($i=0; $i -lt $bins.Length; $i++) {
        [pscustomobject]@{Second=$i;Presents=$bins[$i]}
    }
    $timeline | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Output 'per-second.csv')
}
$peak = if ($bins.Length) { ($bins | Measure-Object -Maximum).Maximum }
$worst30 = $null
if ($bins.Length -ge 30) {
    $rolling = 0
    for ($i=0; $i -lt $bins.Length; $i++) {
        $rolling += $bins[$i]
        if ($i -ge 30) { $rolling -= $bins[$i-30] }
        if ($i -ge 29 -and ($null -eq $worst30 -or $rolling -lt $worst30)) { $worst30=$rolling }
    }
}
$heavy = @($windows | Where-Object { $_.Complete -and $null -ne $_.GpuBusyPct -and $_.GpuBusyPct -gt 80 })
$heavyCount = ($heavy | Measure-Object Frames -Sum).Sum
$heavyMs = ($heavy | ForEach-Object { $_.Frames * 1000.0 / $_.FPS } | Measure-Object -Sum).Sum
$covered = $verified -and $closed -and [math]::Abs($seconds-$requested) -le 1 -and $total.MissingMs -lt 250
$score = [pscustomobject]@{
    Scene=$scene
    ObservedSec=[math]::Round($seconds,2)
    Complete=$covered
    RecorderOK=$verified
    MarkerOK=$closed
    AverageFPS=$total.FPS
    GPUHeavyFPS=$(if ($heavyMs -gt 0) { [math]::Round(1000*$heavyCount/$heavyMs,2) })
    GPUHeavyWindows=$heavy.Count
    Worst30sFPS=$(if ($null -ne $worst30) { [math]::Round($worst30/30,2) })
    Peak1sFPS=$peak
    Worst1sFPS=$(if ($bins.Length) { ($bins | Measure-Object -Minimum).Minimum })
    SlowestOnePctFPS=$total.SlowestOnePctFPS
    P99ms=$total.P99ms
    P95ms=$total.P95ms
    Frames=$total.Frames
    MeanGpuBusyMs=$total.MeanGpuBusyMs
    PresentWithin30FpsBudgetPct=$total.PresentWithin30FpsBudgetPct
    MeanPresentMs=$total.MeanPresentMs
    UntilDisplayedSamples=$total.UntilDisplayedSamples
    MeanUntilDisplayedMs=$total.MeanUntilDisplayedMs
    P95UntilDisplayedMs=$total.P95UntilDisplayedMs
    DisplayIntervals=$total.DisplayIntervals
    DisplayP99ms=$total.DisplayP99ms
    DisplayOver100ms=$total.DisplayOver100ms
    DisplayWithin30FpsBudgetPct=$total.DisplayWithin30FpsBudgetPct
    MeanWithin60=$total.MeanWithin60
    MeanFrameMs=$total.MeanFrameMs
    PeakFrameMs=$total.PeakFrameMs
    PeakBelow80ms=$total.PeakBelow80ms
    PeakBelow100ms=$total.PeakBelow100ms
    AtLeast80ms=$total.AtLeast80ms
    AtLeast100ms=$total.AtLeast100ms
    Within60msPct=$total.Within60msPct
    Over60ms=$total.Over60ms
    MissingMs=$total.MissingMs
    Over100ms=$total.Over100ms
    GpuBusyPct=$total.GpuBusyPct
}
if ($Application -eq 'larp.exe') {
    $score | Add-Member NoteProperty Source 'External Larp-Navi (larp.exe)'
    $score | Add-Member NoteProperty Settings 'Build, profile, resolution and frame generation unverified.'
}
$score | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Output 'scene-summary.csv')
$score | Format-List | Out-Host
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
    "AverageFPS=$($total.FPS)"
    "FramesWithin50msPercent=$($total.Within50msPercent)"
    "CaptureDurationValidated=$([math]::Abs($seconds-$requested) -le 1)"
    "RecorderOK=$verified"
    "MarkerOK=$closed"
    "Result=$(if ($covered) {'FULL_SPAN_REVIEW_ROUTE'} else {'INCOMPLETE_REVIEW_ONLY'})"
) | Set-Content -LiteralPath (Join-Path $Output 'capture-validation.txt') -Encoding UTF8
