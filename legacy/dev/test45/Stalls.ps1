# Include extra recordings even when they cannot support a paired timing claim.
# PSO work is aggregate worker time. Multiple builds can run at once.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$report=Join-Path $Output 'test45-stalls.csv'
$events=Join-Path $Output 'test45-stall-events.csv'
foreach ($file in $report,$events) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$captures=[IO.FileInfo]::new("$Output\test45-capture.csv")
if (!$captures.Exists -or $captures.Length -gt 1MB) { return }
$segments=@(Import-Csv -LiteralPath $captures.FullName)
if (!$segments.Count -or $segments.Count -gt 16) { return }
$details=[Collections.Generic.List[object]]::new()
$seen=@{}
foreach ($cap in $segments) {
    if ($cap.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z' -or $seen.ContainsKey($cap.Segment)) { return }
    $seen[$cap.Segment]=$true
}
$results=foreach ($cap in $segments) {
    $id=$cap.Segment
    if ($cap.Rows -notmatch '^[1-9]\d{0,5}$' -or [int]$cap.Rows -gt 100000) { continue }
    $path=[IO.FileInfo]::new("$Output\$id\pacing.csv")
    if (!$path.Exists -or !$path.Length -or $path.Length -gt 128MB) { continue }
    $valid=$true
    $reader=[IO.File]::OpenText($path.FullName)
    $aligned=0; $late=0; $both=0; $active=0; $count=0; $largest=0.0; $prev=-1
    $overlapMs=0.0; $lateMs=0.0
    $localEvents=[Collections.Generic.List[object]]::new()
    try {
        # The generated CSV contains hundreds of metrics. Only split the scalar prefix.
        $sep=[char[]]@(',')
        $head=$reader.ReadLine().Split($sep,65)
        $map=@{}
        for ($i=0;$i -lt [Math]::Min(64,$head.Length);$i++) {
            $name=$head[$i].Trim('"')
            if ($map.ContainsKey($name)) { $valid=$false;break }
            $map[$name]=$i
        }
        $last=0
        foreach ($name in 'OffsetMs','PresentOrdinal','MsBetweenPresents','NativeMatch','pso_build_us_delta') {
            if (!$map.ContainsKey($name)) { $valid=$false;break }
            $last=[Math]::Max($last,$map[$name])
        }
        foreach ($key in 'MsGPUBusy','MsGPUWait') {
            if ($map.ContainsKey($key)) { $last=[Math]::Max($last,$map[$key]) }
        }
        if (!$valid) { continue }
        while ($null -ne ($line=$reader.ReadLine())) {
            $count++
            $v=$line.Split($sep,($last+2))
            if ($count -gt [int]$cap.Rows -or $v.Length -le $last) { $valid=$false;break }
            $frame=$v[$map.MsBetweenPresents].Trim('"')
            $offset=$v[$map.OffsetMs].Trim('"')
            $index=$v[$map.PresentOrdinal].Trim('"')
            if ($frame -notmatch '^\d{1,6}(\.\d{1,20})?$' -or [double]$frame -le 0 -or
                $offset -notmatch '^\d{1,6}(\.\d{1,20})?$' -or $index -notmatch '^\d{1,10}$' -or [long]$index -le $prev) {
                $valid=$false;break
            }
            $prev=[long]$index
            $largest=[Math]::Max($largest,[double]$frame)
            $us=$null
            $match=$v[$map.NativeMatch].Trim('"') -ceq 'Aligned'
            if ($match) {
                $raw=$v[$map.pso_build_us_delta].Trim('"')
                if ($raw -notmatch '^\d{1,12}$') { $valid=$false;break }
                $us=[long]$raw; $aligned++
                if ($us -gt 0) { $active++ }
            }
            if ([double]$frame -ge 150) {
                $late++
                $lateMs+=[double]$frame
                if ($us -gt 0) { $both++; $overlapMs+=[double]$frame }
                $present=@{}
                foreach ($field in 'MsGPUBusy','MsGPUWait') {
                    if ($map.ContainsKey($field)) {
                        $metric=$v[$map[$field]].Trim('"')
                        if ($metric -match '^\d{1,6}(\.\d{1,20})?$') { $present[$field]=$metric }
                    }
                }
                $localEvents.Add([pscustomobject]@{
                    Segment=$id; PresentOrdinal=$index; OffsetMs=$offset; FrameMs=$frame
                    GpuBusyMs=$present.MsGPUBusy; GpuWaitMs=$present.MsGPUWait
                    NativeAligned=$match; ConcurrentPipelineWorkerUs=$us
                })
            }
        }
    } finally { $reader.Dispose() }
    if (!$valid -or $count -ne [int]$cap.Rows) { continue }
    $details.AddRange($localEvents)
    # Use window counters for totals so a native sample cannot be counted
    # twice merely because it aligns with multiple presentation intervals.
    $totals=@{}; $covered=0; $windows=0
    $file=[IO.FileInfo]::new("$Output\$id\bottleneck-windows.csv")
    if ($file.Exists -and $file.Length -le 4MB) {
        $rows=@(Import-Csv -LiteralPath $file.FullName)
        $lastStart=-1
        $keys='pso_builds_delta','pso_build_us_delta','pso_first_cold_delta','shader_misses_delta','pso_blob_skip_delta','pso_admission_denied_delta','ram_shader_misses_delta'
        $values=@{}
        $ok=$rows.Count -gt 0 -and $rows.Count -le 18
        foreach ($row in $rows) {
            if ($row.StartSecond -notmatch '^(0|[1-9]0|1[0-7]0)$' -or [int]$row.StartSecond -le $lastStart) { $ok=$false; break }
            $lastStart=[int]$row.StartSecond
            if ($row.Complete -eq 'True') { $covered++ }
            foreach ($key in $keys) {
                if ($row.$key -notmatch '^\d{1,14}$') { $ok=$false;break }
                $values[$key]=[long]$values[$key]+[long]$row.$key
            }
            if (!$ok) { break }
        }
        if ($ok) { $totals=$values; $windows=$rows.Count } else { $covered=0 }
    }
    [pscustomobject][ordered]@{
        Segment=$id; Eligible=$cap.BenchmarkEligible; Frames=$count; PeakMs=$largest
        Aligned=$aligned; WithBuildWork=$active; AtLeast150ms=$late; AtLeast150msWithBuildWork=$both
        SlowIntervalsMs=[math]::Round($lateMs,3)
        SlowIntervalsWithBuildWorkMs=[math]::Round($overlapMs,3)
        RecordedWindows=$windows; CompleteWindows=$covered; PipelineBuilds=$totals.pso_builds_delta
        AggregatePipelineWorkerUs=$totals.pso_build_us_delta; FirstCold=$totals.pso_first_cold_delta
        SkippedBlobs=$totals.pso_blob_skip_delta; AdmissionsDenied=$totals.pso_admission_denied_delta
        RamShaderMisses=$totals.ram_shader_misses_delta; ShaderMisses=$totals.shader_misses_delta; Scope='All recorded windows including partial. Overlap is not causal.'
    }
    if ($late) { Write-Host "Patrick Pipeline    $id    $both of $late frames at least 150 ms coincided with pipeline builds." }
}
if ($results) { $results | Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8 }
if ($details.Count) { $details | Export-Csv -LiteralPath $events -NoTypeInformation -Encoding UTF8 }
