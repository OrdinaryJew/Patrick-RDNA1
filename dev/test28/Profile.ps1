# Keep evidence from interrupted sessions separate from scored driving runs.
# Reads the recorder's validation receipt and a bounded log tail. No new
# PresentMon pass outside the selected AMD window, no RGP parsing here.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Session,[Parameter(Mandatory)][string]$Output,
    [ValidateSet(28)][int]$Generation=28)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '28') { throw 'Expected a Test 28 capture.' }
$status=Join-Path $Output 'status.txt'
if ($meta.CaptureMode -notin 'Diagnostic','Clean' -or $meta.Rgp -eq 'True') { throw 'Unexpected Test 28 capture mode.' }
# Reprocessing a report must never inherit telemetry from the previous
# attempt. Only clear the three derived views in the report directory.
foreach ($name in 'amd-profile-window.csv','amd-profile-presents.csv','amd-profile-sensors.csv') {
    [IO.File]::Delete((Join-Path $Output $name))
}
$amd=($meta.CaptureMode -eq 'Diagnostic' -and $meta.ProfileGpu -eq 'True' -and $meta.AmdWindowSeconds -eq '300')
$windows=@()
if ($amd) {
    try {
        & "$PSScriptRoot\..\test19\Profile.ps1" -Session $Session -Output $Output -Generation $Generation
        if ([IO.File]::Exists("$Output\amd-profile-window.csv")) {
            $windows=@(Import-Csv -LiteralPath "$Output\amd-profile-window.csv")
        }
    } catch {
        Add-Content -LiteralPath $status -Value "AMD time alignment unavailable. Raw data retained. $($_.Exception.Message)"
    }
}
function Read-LogTail21([string]$Path) {
    # PowerShell console redirects can produce UTF-16LE. Let the reader
    # identify the BOM before skipping older messages and shader lists.
    $reader=[IO.File]::OpenText($Path)
    try {
        [void]$reader.Peek()
        if ($reader.BaseStream.Length -gt 1MB) {
            $reader.DiscardBufferedData()
            [void]$reader.BaseStream.Seek(-1MB,[IO.SeekOrigin]::End)
        }
        return (($reader.ReadToEnd() -replace '\x1b\[[0-9;]*m','') -replace '\s+',' ')
    } finally { $reader.Dispose() }
}
$failure=$null
$code=$null
$submission=$null
$queue=$null
$fence=$null
$flights=$null
$dred=$null
foreach ($file in (Get-ChildItem -LiteralPath $Output -File -Filter 'larp-*.log' | Sort-Object LastWriteTimeUtc -Descending)) {
    $tail=Read-LogTail21 $file.FullName
    if ($tail -notmatch 'host GPU device removed|host GPU failure:|device removal: collecting DRED data') { continue }
    $failure='GPU failure'
    if ($tail -match 'host GPU device removed') { $failure='Device removed' }
    if ($tail -match '(?i)host GPU (?:failure:|device removed).{0,1200}?(0x887a[0-9a-f]{4})') {
        $code=$Matches[1]
        if ($code -eq '0x887a0006') { $failure='GPU hang' }
    }
    if ($tail -match '\bsubmission=(\d+) queue=([a-zA-Z0-9_]+) target_fence=(\d+)') {
        $submission=$Matches[1]; $queue=$Matches[2]; $fence=$Matches[3]
    }
    if ($tail -match 'in the line at the removal: (\d+) flights') { $flights=$Matches[1] }
    if ($tail -match 'no GPU diagnostics requested') { $dred='Off' }
    elseif ($tail -match 'device removal: DRED') { $dred='See log' }
    Add-Content -LiteralPath $status -Value "Test 28 $failure $code. Check the runtime log. Capture excluded from route comparisons."
    break
}
$markers=@(if ([IO.File]::Exists("$Session\markers.csv")) { Import-Csv -LiteralPath "$Session\markers.csv" })
$segments=@(Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*' |
    Where-Object Name -Match '^Manual\d+-\d+$' | Select-Object -ExpandProperty Name)
foreach ($marker in $markers) {
    if ($marker.Event -eq 'Start' -and $marker.Scene -match '^Manual\d+$' -and $marker.StartQPC -match '^\d+$') {
        # A crash before the splitter ran can still leave a start marker.
        $id="$($marker.Scene)-$($marker.StartQPC)"
        if ($id -notin $segments) { $segments+=$id }
    }
}
if (!$segments.Count) { $segments=@('Session') }
$peaks=@(if ([IO.File]::Exists("$Output\test28-peaks.csv")) { Import-Csv -LiteralPath "$Output\test28-peaks.csv" })
$reports=foreach ($segment in $segments) {
    $scene,$qpc=$segment -split '-',2
    $events=@($markers | Where-Object { $_.Scene -eq $scene -and $_.StartQPC -eq $qpc })
    $started=@($events | Where-Object { $_.Event -eq 'Start' -and $_.Seconds -eq '180' }).Count -eq 1
    $ended=$events.Event -contains 'End'
    $cancelled=$events.Event -contains 'Cancel'
    $validated=$false
    $observed=$null
    $count=$null
    $receipt="$Output\$segment\capture-validation.txt"
    if ([IO.File]::Exists($receipt)) {
        foreach ($line in [IO.File]::ReadLines($receipt)) {
            if ($line -match '^DataRows=(\d+)$') { $count=[long]$Matches[1] }
            if ($line -match '^PresentSpanSeconds=(\d+(?:\.\d+)?)$') { $observed=[double]$Matches[1] }
            if ($line -eq 'CaptureDurationValidated=True') { $validated=$true }
        }
    }
    $full=$started -and $ended -and !$cancelled -and $validated -and $count -ge 2 -and
        $observed -ge 179 -and $observed -le 181
    $matching=@($windows | Where-Object Manual -eq $scene)
    $both=@($matching | Where-Object { $_.Complete -eq 'True' -and $_.ManualCovered -eq 'True' }).Count -gt 0
    $adapter=$matching | Sort-Object Complete,ManualCovered,Samples -Descending | Select-Object -First 1
    $timing=@($peaks | Where-Object Segment -eq $segment)
    $workPath="$Output\$segment\workload-summary.csv"
    $work=@(if ([IO.File]::Exists($workPath)) { Import-Csv -LiteralPath $workPath })
    $reason=if ($failure) { $failure } elseif ($cancelled) { 'Cancelled' }
        elseif (!$started) { 'No validated start' } elseif (!$full) { 'Partial manual' }
        elseif ($work.Count -ne 1 -or $work[0].Checks -ne 'OK') { 'Review workload coverage' }
        elseif ($timing.Count -ne 1 -or $timing[0].Gaps -ne '0' -or $timing[0].Complete -ne 'True') {
            'Review timing coverage'
        } else { 'Complete' }
    [pscustomobject][ordered]@{
        Segment=$segment; Mode=$meta.CaptureMode; Status=$reason; BenchmarkEligible=($reason -eq 'Complete')
        ManualEnded=$ended; ManualComplete=$full; PresentSpanSeconds=$observed; Rows=$count
        AmdComplete=$(if ($amd) { $both })
        AmdWindowStatus=$(if (!$amd) { 'Off' } elseif ($both) { 'Complete' }
            elseif (!$adapter) { 'No aligned window' } elseif ($adapter.Adapter -eq 'Unavailable') { 'No sensor samples' }
            else { 'Partial' })
        Adapter=$adapter.Adapter; ManualCovered=$adapter.ManualCovered
        SensorCoverage=$adapter.SensorCoverage; PresentCoverage=$adapter.PresentCoverage
        SensorTailMs=$(if ($adapter.LastSensorUtcMs) { [long]$adapter.EndExclusiveUtcMs-[long]$adapter.LastSensorUtcMs })
        PresentTailMs=$(if ($adapter.LastPresentUtcMs) { [long]$adapter.EndExclusiveUtcMs-[long]$adapter.LastPresentUtcMs })
        RgpRequested=$false; TraceBytes=0
        GpuError=$code; Submission=$submission; Queue=$queue; Fence=$fence; PendingSubmissions=$flights; Dred=$dred
    }
    if ($reason -ne 'Complete' -and !$cancelled) {
        Add-Content -LiteralPath $status -Value "Test 28 $segment $reason. Observed manual span $observed s. Diagnostic evidence only."
    }
}
$reports | Export-Csv -LiteralPath "$Output\test28-capture.csv" -NoTypeInformation -Encoding UTF8

# Preserve measured intervals even when a capture is short. Make the exclusion
# visible to consumers that only import the per-drive summary.
$path="$Output\test28-summary.csv"
if ([IO.File]::Exists($path)) {
    $summary=@(Import-Csv -LiteralPath $path)
    foreach ($row in $summary) {
        $capture=@($reports | Where-Object Segment -eq $row.Segment)
        $valid=$capture.Count -eq 1 -and $capture[0].BenchmarkEligible
        $label=if ($capture.Count -eq 1) { $capture[0].Status } else { 'Missing capture receipt' }
        $row | Add-Member -NotePropertyName CaptureStatus -NotePropertyValue $label -Force
        $row | Add-Member -NotePropertyName BenchmarkEligible -NotePropertyValue $valid -Force
    }
    if ($summary.Count) { $summary | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8 }
}
