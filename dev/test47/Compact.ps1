# Compact 40 observations use two independent clocks. Native window deltas
# cover complete ten-second windows. The CPU sidecar is cumulative and
# sampled every fourth native present, inside the marked drive only.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$result=Join-Path $Output 'test47-compact.csv'
if ([IO.File]::Exists($result)) { [IO.File]::Delete($result) }
$profilePath=Join-Path $Output 'active-profile.txt'
$capturesPath=Join-Path $Output 'test47-capture.csv'
if (![IO.File]::Exists($profilePath) -or ![IO.File]::Exists($capturesPath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '47' -or $meta.CaptureMode -cnotin 'Clean','Diagnostic') { return }
$captures=@(Import-Csv -LiteralPath $capturesPath)
$path=Join-Path $Output 'patrick-compact40.txt'
$samples=[Collections.Generic.List[object]]::new()
$status='Unavailable'
if ([IO.File]::Exists($path)) {
    try {
        if ([IO.FileInfo]::new($path).Length -gt 6MB) { throw 'Oversize snapshot file.' }
        $lines=[IO.File]::ReadAllLines($path)
        $header='UtcMs,Epoch,Grouped,UploadsSaved,HeadersOmitted,Unproven,Counted,Multi,Split,Other'
        if ($lines.Count -gt 32769 -or $lines.Count -lt 2 -or $lines[0] -cne $header) {
            throw 'Missing or incompatible snapshot header.'
        }
        $prior=$null
        for ($i=1;$i -lt $lines.Count;$i++) {
            if ($lines[$i] -cnotmatch '\A[0-9]{1,14}(,[0-9]{1,14}){9}\z') { throw 'Invalid counter.' }
            [long[]]$values=$lines[$i].Split(',')
            if (!$values[0] -or !$values[1] -or $values[1]%4) { throw 'Invalid sample boundary.' }
            if ($null -ne $prior) {
                if ($values[0] -lt $prior[0] -or $values[1] -le $prior[1]) { throw 'Out of order sample.' }
                for ($j=2;$j -lt 10;$j++) {
                    if ($values[$j] -lt $prior[$j]) { throw 'Counters reset within a run.' }
                }
            }
            if ($meta.CaptureMode -ceq 'Diagnostic' -and $values[4]) { throw 'Diagnostic headers omitted.' }
            $samples.Add($values)
            $prior=$values
        }
        $status='No overlap'
    } catch {
        $samples.Clear()
        $status='Rejected'
        Write-Warning "Compact snapshot ignored. $($_.Exception.Message)"
    }
}

$fields='native_present_ok_delta','mesh_global_barriers_delta','immediate_indirect_delta',
    'mesh_scoped_uavs_delta','raster36_commands_delta','mesh19_index_dispatches_delta'
$report=foreach ($capture in $captures) {
    $segment=$capture.Segment
    if ($segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,19}\z' -or
        $capture.Mode -cne $meta.CaptureMode -or $capture.Status -cne 'Complete' -or
        $capture.ManualEnded -ne 'True' -or $capture.ManualComplete -ne 'True' -or
        $capture.BenchmarkEligible -ne 'True' -or
        @($captures | Where-Object Segment -eq $segment).Count -ne 1) { continue }
    $timeline=Join-Path (Join-Path $Output $segment) 'bottleneck-windows.csv'
    if (![IO.File]::Exists($timeline) -or [IO.FileInfo]::new($timeline).Length -gt 2MB) { continue }
    $windows=@(Import-Csv -LiteralPath $timeline)
    $seen=@{}
    $sum=@{}
    foreach ($key in $fields) { $sum[$key]=0L }
    $base=$null
    $used=0
    $bad=$false
    foreach ($w in $windows) {
        if ($w.Complete -ne 'True') { continue }
        if ($w.StartSecond -notmatch '\A[0-9]{1,3}\z' -or [int]$w.StartSecond -gt 170 -or
            [int]$w.StartSecond%10 -or $seen.ContainsKey([int]$w.StartSecond) -or
            $w.UTCms -notmatch '\A[0-9]{1,14}(\.[0-9]+)?\z') { $bad=$true; break }
        $seen[[int]$w.StartSecond]=$true
        $origin=[double]$w.UTCms-1000*[int]$w.StartSecond
        if ($null -eq $base) { $base=$origin }
        if ([math]::Abs($base-$origin) -gt 1) { $bad=$true; break }
        foreach ($key in $fields) {
            if ($w.$key -notmatch '\A[0-9]{1,14}\z') { $bad=$true; break }
            $sum[$key]+=[long]$w.$key
        }
        $used++
    }
    $presents=$sum.native_present_ok_delta
    if ($bad -or !$used -or !$presents) { continue }
    $row=[ordered]@{
        Segment=$segment; Mode=$meta.CaptureMode; CompleteWindows=$used; NativePresents=$presents
        GlobalBarriers=$sum.mesh_global_barriers_delta; ImmediateIndirect=$sum.immediate_indirect_delta
        ScopedUavResources=$sum.mesh_scoped_uavs_delta
        GlobalBarriersPerPresent=[math]::Round($sum.mesh_global_barriers_delta/[double]$presents,4)
        LiveCommands=$sum.raster36_commands_delta; IndexDispatches=$sum.mesh19_index_dispatches_delta
        SnapshotStatus=$status; SamplePresents=$null; SampleSpanMs=$null
        CompactCommands=$null; RootUploadsAvoided=$null; HeadersOmitted=$null; HeaderWriteBytesAvoided=$null
        ImmediateBarriersSampled=$null; Unproven=$null; Counted=$null; Multi=$null; Split=$null; Other=$null
        Scope='CPU commands and logical writes. Barrier reasons are exclusive, not evidence of removable waits. No GPU time inferred.'
    }
    $first=$null
    $last=$null
    foreach ($sample in $samples) {
        if ($sample[0] -lt $base -or $sample[0] -ge $base+180000) { continue }
        if ($null -eq $first) { $first=$sample }
        $last=$sample
    }
    if ($null -ne $first -and $last[1] -gt $first[1]) {
        $row.SamplePresents=$last[1]-$first[1]
        $row.SampleSpanMs=$last[0]-$first[0]
        $row.SnapshotStatus=if ($row.SampleSpanMs -lt 175000) { 'Partial' } else { 'Observed' }
        $row.CompactCommands=$last[2]-$first[2]
        $row.RootUploadsAvoided=$last[3]-$first[3]
        $row.HeadersOmitted=$last[4]-$first[4]
        $row.HeaderWriteBytesAvoided=24L*$row.HeadersOmitted
        $row.ImmediateBarriersSampled=0L
        $j=5
        foreach ($reason in 'Unproven','Counted','Multi','Split','Other') {
            $row[$reason]=$last[$j]-$first[$j]
            $row.ImmediateBarriersSampled+=$row[$reason]
            $j++
        }
    }
    [pscustomobject]$row
}
if ($report) { $report | Export-Csv -LiteralPath $result -NoTypeInformation -Encoding UTF8 }
