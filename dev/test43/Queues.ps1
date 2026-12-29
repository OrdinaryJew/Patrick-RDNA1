param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$reports=@('health','windows','frames')
foreach ($key in $reports) {
    [IO.File]::Delete((Join-Path $Output "test43-queue-$key.csv"))
}
# Consume only frame intervals previously checked against the marker, capture
# receipt, continuous PresentMon and manual clock by Timeline.ps1.
foreach ($name in 'active-profile.txt','markers.csv','test43-timeline.csv','test43-timeline-health.csv') {
    if (![IO.File]::Exists((Join-Path $Output $name))) { return }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '43' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
$markers=@(Import-Csv -LiteralPath "$Output\markers.csv")
$health=@(Import-Csv -LiteralPath "$Output\test43-timeline-health.csv")
$timeline=@(Import-Csv -LiteralPath "$Output\test43-timeline.csv")
$temp=Join-Path $Output ('.queue38-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
    foreach ($rec in $health) {
        $segment=$rec.Segment
        if ($rec.PresentStatus -ne 'Valid' -or $segment -cnotmatch '^(Manual[0-9]{1,6})-([1-9][0-9]{0,18})$') { continue }
        $scene=$Matches[1]
        $qpc=$Matches[2]
        $entries=@($markers | Where-Object { $_.Scene -ceq $scene -and $_.StartQPC -eq $qpc -and $_.Seconds -eq '180' })
        if ($entries.Count -ne 2 -or $entries[0].Event -ne 'Start' -or $entries[1].Event -ne 'End' -or
            $entries[0].Frequency -ne $entries[1].Frequency -or $entries[0].Frequency -notmatch '^[1-9][0-9]{0,10}$' -or
            @($health | Where-Object Segment -eq $segment).Count -ne 1) { continue }
        $ticks=[Collections.Generic.List[long]]::new()
        foreach ($r in $timeline) {
            if ($r.Segment -cne $segment) { continue }
            if (!$ticks.Count) { $ticks.Add([long]$r.PreviousQPC) }
            if ($ticks.Count -ne [int]$r.Ordinal -or $ticks[$ticks.Count-1] -ne [long]$r.PreviousQPC -or
                [long]$r.PresentQPC -le [long]$r.PreviousQPC) { $ticks.Clear();break }
            $ticks.Add([long]$r.PresentQPC)
        }
        if ($ticks.Count -lt 2 -or ($ticks.Count-1) -ne [int]$rec.PresentIntervals) {
            Write-Warning "No queue mapping for $segment because the timing rows disagree."
            continue
        }
        if (!('Patrick.Test43.Queue38' -as [type])) {
            if ($PSVersionTable.PSVersion.Major -le 5) {
                Add-Type -Path "$PSScriptRoot\Queue38.cs" -ReferencedAssemblies 'System.dll','System.Core.dll'
            } else {
                Add-Type -Path "$PSScriptRoot\Queue38.cs"
            }
        }
        [Patrick.Test43.Queue38]::Build("$Output\patrick-queues38.txt",$temp,$segment,[long]$qpc,
            [long]$entries[0].Frequency,$ticks.ToArray())
    }
    foreach ($key in $reports) {
        $src=Join-Path $temp "test43-queue-$key.csv"
        if ([IO.File]::Exists($src)) { [IO.File]::Move($src,(Join-Path $Output "test43-queue-$key.csv")) }
    }
} finally {
    foreach ($key in $reports) { [IO.File]::Delete((Join-Path $temp "test43-queue-$key.csv")) }
    [IO.Directory]::Delete($temp)
}
