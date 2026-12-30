[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\..\test2\Analyze.ps1" -Output $Output
$status = Join-Path $Output 'status.txt'
$profileData = Get-Content "$Output/active-profile.txt" -Raw | ConvertFrom-StringData
$res = Import-Csv "$Output/resolution.csv"
$wanted = if ($profileData.Generation -in '7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { '1920x1080' } else { '1280x720' }
if ($profileData.Generation -eq '62' -and $profileData.Navi62 -eq 'True') { $wanted='1280x720' }
if ($res.Internal -ne $wanted) {
    Add-Content $status "Check internal render size. Observed $($res.Internal). Excluded from matched comparisons."
}
if (!(Test-Path "$Output/native.csv")) { return }
$useCache17 = $profileData.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output
if ($useCache17) {
    $first = $PatrickReport17.Frames[0]
    $last = $PatrickReport17.Frames[-1]
} else {
    $first = Import-Csv "$Output/native.csv" | Select-Object -First 1
    $last = Import-Csv "$Output/native.csv" | Select-Object -Last 1
}
if (!$first -or !$last -or !$last.PSObject.Properties['surface_targets_total']) {
    Add-Content $status 'INCOMPLETE: missing Test 3 counters.'
    return
}
# Pool placement normally happens before the manual window. Retain run
# totals too, so an active guard cannot look like a zero-hit experiment.
$totals = [ordered]@{Trial=$profileData.Trial}
foreach ($field in $last.PSObject.Properties.Name) {
    if ($field -like '*_total') { $totals[$field] = $last.$field }
}
[pscustomobject]$totals | Export-Csv "$Output/probe-totals.csv" -NoTypeInformation
if ($profileData.Trial -in 'Surface','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') {
    if (![long]$last.surface_targets_total) { Add-Content $status 'Surface did not isolate any eligible targets. Treat the visual comparison as inconclusive.' }
    if ([long]$last.surface_denied_total) { Add-Content $status 'Surface reached its admission limit. Some eligible targets kept their normal placement.' }
}
if ($profileData.Trial -in 'Inspect','Surface' -or $profileData.TraceBindings -eq 'True') {
    if ([long]$last.trace_overflow_total) { Add-Content $status 'Trace capacity or write limit reached. Review marker coverage.' }
    if (!(Test-Path "$Output/marker-bindings.csv")) { Add-Content $status 'INCOMPLETE: no usable before/near marker pair.' }
}
if ($profileData.ProfileGpu -ne 'True' -or !(Test-Path "$Output/native.phases.csv")) { return }
# Keep one record per timestamp interval. The parallel compute queue
# overlaps graphics, and named gap breakdowns already belong to their parent.
$origin = [double]$first.utc_ms - [double]$first.elapsed_us / 1000.0
if ($useCache17) { Read-PatrickPhases17 -Cache $PatrickReport17 -Origin $origin }
if ($useCache17 -and $null -ne $PatrickReport17.Windows) {
    $windows = $PatrickReport17.Windows
} else {
    $windows = [Collections.Generic.List[object]]::new()
    $window = $null
    $prior = $null
    Import-Csv "$Output/native.phases.csv" | ForEach-Object {
        $stamp = [long]$_.elapsed_us
        if (!$window -or $stamp -ne $window.Stamp) {
            if ($window) { $prior = $window.End }
            $window = [pscustomobject]@{
                Stamp=$stamp; Start=$prior; End=($origin + $stamp / 1000.0); Frames=[long]$_.frames
                Main=0.0; Async=0.0; MeshCS=0.0; Raster=0.0; Corner27=0.0; CornerSpans27=0.0; Compact=0.0; Prepare=0.0
                Compute=0.0; Pass39=0.0; Pass22=0.0; Ambient=0.0; Pipelines=@{}; Programs=@{}; Spans=@{}; Longest=@{}; Gaps=0.0; Draws=0.0
            }
            $windows.Add($window)
        }
        $name = $_.phase
        $ms = [double]$_.ms_per_frame
        if ($name.StartsWith('between lists:')) { return }
        if ($name.EndsWith(' (compute queue)')) { $window.Async += $ms; return }
        $window.Main += $ms
        if ($name -eq 'between lists') { $window.Gaps += $ms }
        if ($name.StartsWith('draws:')) { $window.Draws += $ms }
        $groupKey=$null
        if ($name -match '^compute ([0-9a-fA-F]{16})( |$)') {
            $groupKey=$Matches[1]
            $window.Programs[$groupKey] += $ms
        } elseif ($name.StartsWith('mesh compute:') -or $name.StartsWith('mesh raster:')) {
            $groupKey=$name
            $window.Pipelines[$name] += $ms
        }
        if ($groupKey -and $profileData.Generation -in '13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $_.stretches_per_frame -match '^\d+(\.\d+)?$') {
            $window.Spans[$groupKey] += [double]$_.stretches_per_frame
            if ($_.longest_ms -match '^\d+(\.\d+)?$') {
                $window.Longest[$groupKey]=[math]::Max([double]$window.Longest[$groupKey],[double]$_.longest_ms)
            }
        }
        if ($name -eq 'mesh emulation compute' -or $name.StartsWith('mesh compute:')) { $window.MeshCS += $ms }
        elseif ($name -ceq 'mesh corner27 raster') {
            $window.Raster += $ms
            $window.Corner27 += $ms
            if ($_.stretches_per_frame -match '^\d+(\.\d+)?$') { $window.CornerSpans27 += [double]$_.stretches_per_frame }
        }
        elseif ($name -eq 'mesh emulation raster' -or $name.StartsWith('mesh raster:')) { $window.Raster += $ms }
        elseif ($name -eq 'mesh emulation compact') { $window.Compact += $ms }
        elseif ($name -eq 'mesh emulation prepare') { $window.Prepare += $ms }
        elseif ($name.StartsWith('compute ')) {
            $window.Compute += $ms
            if ($name.StartsWith('compute 39f0e9aeb156a61c')) { $window.Pass39 += $ms }
            if ($name.StartsWith('compute 22f4971293b8fdcc')) { $window.Pass22 += $ms }
        } elseif ($name.StartsWith('layer: ambient ')) { $window.Ambient += $ms }
    }
}
# A visual marker may come well after the automatic or manual segment.
# Keep all overlapping full GPU intervals, with their actual boundaries.
if (Test-Path "$Output/events.csv") {
    $context = foreach ($event in (Import-Csv "$Output/events.csv")) {
        $at = [DateTimeOffset]::Parse($event.UTC).ToUnixTimeMilliseconds()
        foreach ($sample in $windows) {
            if ($null -eq $sample.Start -or $sample.End -le ($at-2000) -or $sample.Start -ge ($at+2000)) { continue }
            foreach ($kind in 'Pipelines','Programs') {
                foreach ($entry in ($sample.$kind.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 5)) {
                    [pscustomobject]@{
                        Event=$event.Event; UTC=$event.UTC; FromMarkerMs=[math]::Round($sample.Start-$at)
                        ToMarkerMs=[math]::Round($sample.End-$at); Frames=$sample.Frames; Group=$kind
                        Label=$entry.Key; MsPerFrame=[math]::Round($entry.Value,5)
                        RunLostMarks=$last.gpu_marks_lost_total; RunFailedStampAllocations=$last.gpu_stamp_alloc_failed_total
                    }
                }
            }
        }
    }
    if ($context) { $context | Export-Csv "$Output/marker-pipelines.csv" -NoTypeInformation }
}
foreach ($part in (Get-ChildItem -LiteralPath $Output -Directory)) {
    $dir = $part.FullName
    if (!(Test-Path "$dir/capture-clock.txt")) { continue }
    $clock = Get-Content "$dir/capture-clock.txt" -Raw | ConvertFrom-StringData
    $begin = [DateTimeOffset]::Parse($clock.CaptureStartUTC).ToUnixTimeMilliseconds()
    $finish = [DateTimeOffset]::Parse($clock.CaptureEndUTC).ToUnixTimeMilliseconds()
    $inside = @($windows | Where-Object { $null -ne $_.Start -and $_.Start -ge $begin -and $_.End -le $finish -and $_.End -gt $_.Start -and $_.Frames -gt 0 })
    if (!$inside.Count) { Add-Content $status "No full GPU intervals for $($part.Name)."; continue }
    $frames = ($inside | Measure-Object Frames -Sum).Sum
    $stats = [ordered]@{Windows=$inside.Count; Frames=$frames}
    foreach ($k in 'Main','Async','MeshCS','Raster','Compact','Prepare','Compute','Pass39','Pass22','Ambient','Gaps','Draws') {
        $sum = 0.0
        foreach ($w in $inside) { $sum += $w.$k * $w.Frames }
        $stats[$k+'Ms'] = [math]::Round($sum / $frames,4)
    }
    $stats.MeshMs = [math]::Round($stats.MeshCSMs + $stats.RasterMs + $stats.CompactMs + $stats.PrepareMs,4)
    if ($profileData.Generation -in '27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        # Nested in RasterMs, never add the same time to MeshMs twice.
        $cornerTime=0.0
        $cornerSpans=0.0
        foreach ($w in $inside) {
            $cornerTime += $w.Corner27 * $w.Frames
            $cornerSpans += $w.CornerSpans27 * $w.Frames
        }
        $stats.DirectVertexMs=[math]::Round($cornerTime/$frames,6)
        $stats.DirectVertexSpans=[math]::Round($cornerSpans)
    }
    $stats.TimingStatus = 'Unverified'
    if (Test-Path "$dir/workload-summary.csv") {
        $work = Import-Csv "$dir/workload-summary.csv"
        if ($work.DiagnosticCounters -eq 'True') {
            $stats.TimingStatus = 'OK'
            $stats.LostMarks = $work.gpu_marks_lost
            $stats.CoveragePct = [math]::Round(100.0*$frames/[long]$work.NativePresents,2)
            if ([long]$work.gpu_marks_lost -or [long]$work.gpu_stamp_alloc_failed -or
                $stats.CoveragePct -lt 90 -or $stats.CoveragePct -gt 105 -or $work.Checks -ne 'OK') {
                $stats.TimingStatus = 'Review'
                Add-Content $status "Review GPU timing for $($part.Name) before comparing. See gpu-summary.csv and workload-summary.csv."
            }
        }
    }
    [pscustomobject]$stats | Export-Csv "$dir/gpu-summary.csv" -NoTypeInformation
    $inside | Select-Object Start,End,Frames,Main,Async,MeshCS,Raster,Compact,Prepare,Compute,Pass39,Pass22,Ambient,Gaps,Draws |
        Export-Csv "$dir/gpu-windows.csv" -NoTypeInformation
    if ($profileData.Generation -in '9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot/../test9/Hotspots.ps1" -Intervals $inside -Folder $dir -TimingStatus $stats.TimingStatus
    }
    if ($profileData.Generation -in '12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot/../test12/Compute.ps1" -Intervals $inside -Folder $dir -TimingStatus $stats.TimingStatus
    }
    if ($profileData.Generation -in '13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot/../test12/Compute.ps1" -Intervals $inside -Folder $dir -TimingStatus $stats.TimingStatus -Mesh
    }
    # Rank compute programs over all in-range frames, including zero-cost windows.
    $programs = @{}
    foreach ($w in $inside) {
        foreach ($key in $w.Programs.Keys) { $programs[$key] += $w.Programs[$key] * $w.Frames }
    }
    if ($programs.Count) {
        $programs.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 40 |
            ForEach-Object { [pscustomobject]@{Shader=$_.Key; MsPerFrame=[math]::Round($_.Value/$frames,5); TimingStatus=$stats.TimingStatus} } |
            Export-Csv "$dir/compute-pipelines.csv" -NoTypeInformation
    }
    $pipelines = @{}
    foreach ($w in $inside) {
        foreach ($key in $w.Pipelines.Keys) { $pipelines[$key] += $w.Pipelines[$key] * $w.Frames }
    }
    if ($pipelines.Count) {
        $pipelines.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 40 |
            ForEach-Object { [pscustomobject]@{Stage=$_.Key; TimingStatus=$stats.TimingStatus; MsPerFrame=[math]::Round($_.Value / $frames,5)} } |
            Export-Csv "$dir/mesh-pipelines.csv" -NoTypeInformation
    }
}
