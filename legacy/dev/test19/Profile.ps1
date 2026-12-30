# One five-minute view over the entire game's ADLX and PresentMon streams.
# The RGP file is a separate single-frame trace, never a 300-second trace.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Session,[Parameter(Mandatory)][string]$Output,[ValidateSet(19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=19)
$ErrorActionPreference='Stop'
if (!('Patrick.Test19.ProfileWindow' -as [type])) { Add-Type -Path "$PSScriptRoot\ProfileWindow.cs" }
$inv=[Globalization.CultureInfo]::InvariantCulture
$status=Join-Path $Output 'status.txt'
function Read-ProfileRows([string]$Name) {
    $path=Join-Path $Session $Name
    if (Test-Path -LiteralPath $path -PathType Leaf) { Import-Csv -LiteralPath $path }
}
# Accept one missing edge sample for a 1 Hz service. Do not join two short
# adapter traces or hide a longer interruption inside a nominal 300s range.
function Test-ProfileCoverage([long[]]$Samples,[long]$From,[long]$Until) {
    $last=$From
    $count=0
    foreach ($stamp in $Samples) {
        if ($stamp -lt $From -or $stamp -ge $Until) { continue }
        if ($stamp -lt $last -or $stamp-$last -gt 2500) { return $false }
        $count++
        $last=$stamp
    }
    return ($count -gt 0 -and $Until-$last -le 2500)
}

$trigger=0L
$signal=Join-Path $Session 'amd-trigger.txt'
if ([IO.File]::Exists($signal)) {
    $value=[IO.File]::ReadAllText($signal).Trim()
    if ($value -cmatch '^\d{13}$') { $trigger=[long]$value }
}
if (!$trigger) {
    # Recovery can have raw frames but no live sidecar.
    $reader=[Patrick.Test19.ProfileWindow]::new((Join-Path $Output 'native.csv'))
    try { $trigger=$reader.Poll($true) }
    finally { $reader.Dispose() }
}
$markers=@(Read-ProfileRows 'markers.csv')
$manual=$null
$ended=$false
foreach ($row in $markers) {
    if ($row.Event -ne 'Start' -or $row.Scene -notmatch '^Manual\d+$' -or $row.Seconds -ne '180' -or
        $row.Frequency -notmatch '^[1-9]\d*$' -or $row.StartQPC -notmatch '^\d+$') { continue }
    $events=@($markers | Where-Object { $_.StartQPC -eq $row.StartQPC -and $_.Scene -eq $row.Scene })
    if ($events.Event -contains 'Cancel') { continue }
    $manual=$row
    $ended=$events.Event -contains 'End'
    break
}
$manualMs=0L
if ($manual) { $manualMs=[DateTimeOffset]::Parse($manual.StartUTC,$inv).ToUnixTimeMilliseconds() }
$start=[Patrick.Test19.ProfileWindow]::Start($trigger,$manualMs,180)
if (!$start) {
    Add-Content -LiteralPath $status -Value 'AMD window unavailable. No sustained geometry or manual start detected. Check raw logs.'
    return
}
$stop=$start+300000L
$reason=if (!$trigger -or ($manual -and $manualMs -lt $trigger)) { 'ManualFallback' }
    elseif ($start -gt $trigger) { 'ShiftedForManual' } else { 'SustainedGeometry' }
$hz=0L
$first=0L
if ($manual) {
    $hz=[long]$manual.Frequency
    $first=[long]$manual.StartQPC-[long](($manualMs-$start)*$hz/1000.0)
} else {
    $anchor=Read-ProfileRows 'opening-anchor.csv' | Select-Object -First 1
    if ($anchor -and $anchor.Frequency -match '^[1-9]\d*$') {
        $hz=[long]$anchor.Frequency
        $epoch=[DateTimeOffset]::Parse($anchor.UTC,$inv).ToUnixTimeMilliseconds()
        $first=[long]$anchor.QPC+[long](($start-$epoch)*$hz/1000.0)
    }
}
$pm=Join-Path $Session 'continuous.csv'
$frames=Join-Path $Output 'amd-profile-presents.csv'
$n=0
$ordinal=0
$snapshotQpc=0L
$metadata=Join-Path $Output 'active-profile.txt'
if ([IO.File]::Exists($metadata)) {
    $profileData=Get-Content -LiteralPath $metadata -Raw | ConvertFrom-StringData
    if ($Generation -lt 25 -and $profileData.TraceTriggerFrame -match '^\d{1,7}$') { $ordinal=[int]$profileData.TraceTriggerFrame }
}
$presentTimes=[Collections.Generic.List[long]]::new()
if ($hz -and [IO.File]::Exists($pm)) {
    $n=[Patrick.Test19.ProfileWindow]::ExportPresents($pm,$frames,$first,$hz,$ordinal,[ref]$snapshotQpc)
    if ($n) {
        foreach ($row in (Import-Csv -LiteralPath $frames)) {
            $presentTimes.Add($start+[long][math]::Floor(([long]$row.TimeInQPC-$first)*1000.0/$hz))
        }
    }
}
$pmOK=Test-ProfileCoverage $presentTimes.ToArray() $start $stop
$pmManual=($ended -and (Test-ProfileCoverage $presentTimes.ToArray() $manualMs ($manualMs+180000L)))
$rows=@(Read-ProfileRows 'amd-adlx.csv' | Where-Object {
    $_.UtcMs -match '^\d{13}$' -and $_.Adapter -match '^\d+$' -and
    [long]$_.UtcMs -ge $start -and [long]$_.UtcMs -lt $stop
})
if ($rows.Count) {
    $rows | Export-Csv -LiteralPath "$Output\amd-profile-sensors.csv" -NoTypeInformation
    $adapters=@($rows | Group-Object Adapter)
} else { $adapters=@([pscustomobject]@{Name='Unavailable';Group=@()}) }
$summary=@(foreach ($adapter in $adapters) {
    $times=[long[]]@($adapter.Group | ForEach-Object { [long]$_.UtcMs })
    $adlxOK=Test-ProfileCoverage $times $start $stop
    $adlxManual=($ended -and (Test-ProfileCoverage $times $manualMs ($manualMs+180000L)))
    [pscustomobject][ordered]@{
        Trigger=$reason
        GeometryUtcMs=$(if ($trigger) { $trigger })
        StartUtcMs=$start
        EndExclusiveUtcMs=$stop
        RequestedSeconds=300
        RequestedRgpFrame=$(if ($ordinal) { $ordinal })
        RawTracePresent=($Generation -lt 25 -and [IO.File]::Exists((Join-Path $Output "Patrick T$Generation - AMD Profile.rgp")))
        EstimatedOrdinalSecondsFromManual=$(if ($snapshotQpc -and $manual -and $hz) {
            [math]::Round(($snapshotQpc-[long]$manual.StartQPC)/[double]$hz,3)
        })
        StartQPC=$(if ($hz) { $first })
        Frequency=$hz
        Adapter=$adapter.Name
        Samples=$times.Count
        FirstSensorUtcMs=$(if ($times.Count) { $times[0] })
        LastSensorUtcMs=$(if ($times.Count) { $times[-1] })
        LastPresentUtcMs=$(if ($presentTimes.Count) { $presentTimes[$presentTimes.Count-1] })
        Presents=$n
        SensorCoverage=$adlxOK
        PresentCoverage=$pmOK
        Complete=($adlxOK -and $pmOK)
        Manual=$(if ($manual) { $manual.Scene })
        ManualStartUtcMs=$(if ($manual) { $manualMs })
        ManualStartOffsetMs=$(if ($manual) { $manualMs-$start })
        ManualEnded=$ended
        ManualCovered=($adlxManual -and $pmManual)
    }
})
$summary | Export-Csv -LiteralPath "$Output\amd-profile-window.csv" -NoTypeInformation
if ($Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
    if ($summary.Complete -notcontains $true -or $summary.ManualCovered -notcontains $true) {
        Add-Content -LiteralPath $status -Value 'Optional AMD window incomplete. The three-minute drive is validated independently.'
    }
} elseif ($summary.Complete -notcontains $true) {
    Add-Content -LiteralPath $status -Value 'AMD window incomplete. Check sensor and present coverage. Raw streams retained when available.'
}
if ($Generation -lt 25 -and $summary.ManualCovered -notcontains $true) {
    Add-Content -LiteralPath $status -Value 'AMD window does not confirm a complete three-minute manual segment.'
}
Write-Host "AMD profile    $reason    $n presents    $($rows.Count) sensor samples. See amd-profile-window.csv."
