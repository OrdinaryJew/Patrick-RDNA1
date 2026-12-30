[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
$status = Join-Path $Output 'status.txt'
# Save the observed sizes separately from the requested output. The launch
# log can contain ANSI color and line wrapping across the resolution string.
$profile = Get-Content "$Output/active-profile.txt" -Raw | ConvertFrom-StringData
$expected = switch ($profile.Trial) {
    'Reference' { '1664x936' }
    default { '1920x1080' }
}
$rejected = $false
$render = $display = 'unknown'
$log = Get-ChildItem -Path $Output -File -Filter 'larp-*.log' | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if ($log) {
    $startup = ((Get-Content -LiteralPath $log.FullName -TotalCount 5000) -join ' ') -replace '\x1b\[[0-9;]*m',''
    $rejected = $startup -match 'LARP_RESOLUTION=\S+\s+is not a value this option takes'
    if ($profile.Generation -in '7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        # The title can report a default before its first frame reset.
        # Use the last pair in the startup sample.
        $sizes = @([regex]::Matches($startup,'renders\s+at\s+(\d+x\d+)\s+of\s+a\s+(\d+x\d+)\s+output'))
        if ($sizes.Count) {
            $startup = $startup.Substring($sizes[-1].Index)
        }
    }
    if ($startup -match 'renders\s+at\s+(\d+x\d+)\s+of\s+a\s+(\d+x\d+)\s+output') {
        $render = $Matches[1]
        $display = $Matches[2]
    } elseif ($startup -match "title's output size this run:\s+(\d+x\d+)") {
        $display = $Matches[1]
    }
}
[pscustomobject]@{Trial=$profile.Trial;Scene=$profile.Scene;Requested=$expected;Internal=$render;Output=$display;Rejected=$rejected;Matched=(!$rejected -and $expected -eq $display)} |
    Export-Csv "$Output/resolution.csv" -NoTypeInformation
if ($rejected) {
    Write-Warning 'Runtime rejected the requested resolution. Excluding this run from comparisons.'
    Add-Content $status 'CHECK SIZE: resolution override rejected, check saved output.'
}
if ($display -ne $expected) { Add-Content $status "CHECK SIZE: expected $expected, observed $display" }
$memory = @()
if (Test-Path "$Output/process-memory.csv") { $memory = @(Import-Csv "$Output/process-memory.csv") }
if (!$memory.Count) { Add-Content $status 'No process memory samples. RAM is unknown.' }
$frames = @()
$useCache17 = $profile.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output
if ($useCache17) { $frames = $PatrickReport17.Frames }
elseif (Test-Path "$Output/native.csv") { $frames = @(Import-Csv "$Output/native.csv") }
$cpuRows = @()
$markers = @()
if ($profile.Generation -in '3','4','5','6','7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
    if ($useCache17) { $cpuRows = $PatrickReport17.Cpu }
    elseif (Test-Path "$Output/native.cpu.csv") { $cpuRows = @(Import-Csv "$Output/native.cpu.csv") }
    if (Test-Path "$Output/events.csv") { $markers = @(Import-Csv "$Output/events.csv") }
}
foreach ($segment in (Get-ChildItem $Output -Directory)) {
    $clockFile = Join-Path $segment.FullName 'capture-clock.txt'
    if (!(Test-Path $clockFile)) { continue }
    $clock = ConvertFrom-StringData (Get-Content $clockFile -Raw)
    $start = [DateTimeOffset]::Parse($clock.CaptureStartUTC).ToUnixTimeMilliseconds()
    $end = [DateTimeOffset]::Parse($clock.CaptureEndUTC).ToUnixTimeMilliseconds()
    $range = { [long]$_.utc_ms -ge $start -and [long]$_.utc_ms -lt $end }
    $ram = @($memory | Where-Object $range)
    $native = @($frames | Where-Object $range)
    $row = [ordered]@{Scene=$clock.Scene; ProcessSamples=$ram.Count; NativeSamples=$native.Count}
    if ($ram.Count) {
        $row.PeakWorkingSetMiB = [math]::Round(($ram | Measure-Object working_set_bytes -Maximum).Maximum / 1MB,1)
        $row.PeakPrivateMiB = [math]::Round(($ram | Measure-Object private_bytes -Maximum).Maximum / 1MB,1)
    }
    if ($native.Count -ge 2) {
        $row.NativeSpanMs = [long]$native[-1].utc_ms - [long]$native[0].utc_ms
        foreach ($key in $native[0].PSObject.Properties.Name) {
            if ($key -like '*_total') { $row[$key.Replace('_total','_delta')] = [long]$native[-1].$key - [long]$native[0].$key }
        }
        if ($row.native_present_ok_delta -gt 0) {
            foreach ($name in 'mesh_batches','mesh_items','mesh_scoped_barriers','mesh_root_reuse','mesh_compute_reuse','depth_boundaries','dropped_draws',
                'slot_conflicts','slot_remaps','cross_pso_skips','depth_flushes','camera_unhooked','camera_empty',
                'camera_recovered','groups_39f0','groups_22f4','split_parts_avoided') {
                if ($row.Contains($name+'_delta')) {
                    $row[$name+'_per_frame'] = [math]::Round($row[$name+'_delta'] / $row.native_present_ok_delta,3)
                }
            }
        }
    }
    [pscustomobject]$row | Export-Csv (Join-Path $segment.FullName 'native-summary.csv') -NoTypeInformation
    if ($profile.Generation -in '3','4','5','6','7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot\..\test3\Workload.ps1" -Dir $segment.FullName -Start $start -Frames $native -Ram $ram -Cpu $cpuRows -Events $markers -Trial $profile.Trial -Profiled ($profile.ProfileGpu -eq 'True') -Version2 ($profile.ReportVersion -eq '2')
    }
}
$trace = Join-Path $Output 'native.bindings.csv'
if (!(Test-Path $trace)) {
    if ($profile.Trial -in 'Trace','Inspect','Surface' -or $profile.TraceBindings -eq 'True') { Add-Content $status 'INCOMPLETE: missing binding trace' }
    return
}
if (!(Test-Path "$Output/events.csv")) { Add-Content $status 'Missing event timestamps.'; return }
$events = @(Import-Csv "$Output/events.csv")
if (!$events.Count) { Add-Content $status 'No markers. Review the raw trace by UTC.'; return }
# Stream once. Keep one count per shader/viewport/descriptor signature per
# observed row, never interpret the deduplicated counts as draw frequencies.
$windows = foreach ($e in $events) {
    [pscustomobject]@{Event=$e.Event;UTC=$e.UTC;At=[datetimeoffset]::Parse($e.UTC).ToUnixTimeMilliseconds();Keys=@{};Before=0;During=0}
}
$count = 0
$last = 0L
foreach ($line in [IO.File]::ReadLines($trace)) {
    if ($line.StartsWith('utc_ms,')) { continue }
    $i = $line.IndexOf(',')
    if ($i -le 0) { continue }
    $ms = [long]$line.Substring(0,$i)
    $last = [math]::Max($ms,$last)
    $count++
    foreach ($w in $windows) {
        $dt = $ms - $w.At
        if ($dt -ge -6000 -and $dt -lt -3500) { $index = 0; $w.Before++ }
        elseif ($dt -ge -1500 -and $dt -lt 1000) { $index = 1; $w.During++ }
        else { continue }
        $key = $line.Substring($i+1)
        if (!$w.Keys.ContainsKey($key)) { $w.Keys[$key] = @(0,0) }
        $w.Keys[$key][$index]++
    }
}
if ($count -ge 300000) { Add-Content $status "Trace limit reached at UTC ms $last. Later events may be missing." }
$summary = foreach ($w in $windows) {
    if (!$w.Before -or !$w.During) { Add-Content $status "Insufficient trace around $($w.UTC)"; continue }
    foreach ($key in $w.Keys.Keys) {
        $v = $w.Keys[$key]
        if (!$v[1]) { continue }
        $s = $key.Split(',')
        [pscustomobject]@{Event=$w.Event;UTC=$w.UTC;Stage=$s[0];Shader=$s[1];Viewport="$($s[2])x$($s[3])";Views=$s[4];Before=$v[0];Near=$v[1];NewNearMarker=($v[0] -eq 0)}
    }
}
if ($summary) {
    $summary | Sort-Object NewNearMarker,Near -Descending | Export-Csv "$Output/marker-bindings.csv" -NoTypeInformation
}
