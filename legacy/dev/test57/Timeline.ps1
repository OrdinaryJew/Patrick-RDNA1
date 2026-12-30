param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
# Only these derived reports can be replaced. In particular, recovery must not
# append duplicate rows or keep a previous diagnostic when processing a clean run.
$reports=@('timeline','frame-groups','timeline-health','compute-inventory','compute-windows','frame-budget','draw-budget','phase-windows','attribution')
foreach ($name in $reports) {
    $path=Join-Path $Output "test57-$name.csv"
    if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
}
foreach ($name in 'active-profile.txt','markers.csv','test57-capture.csv') {
    if (![IO.File]::Exists((Join-Path $Output $name))) { return }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '57' -or $meta.CaptureMode -notin 'Diagnostic','Clean') { return }
$diagnostic=$meta.CaptureMode -eq 'Diagnostic'
if ($meta.ProfileGpu -ne $diagnostic.ToString()) { return }
$captures=@(Import-Csv -LiteralPath "$Output\test57-capture.csv")
$markers=@(Import-Csv -LiteralPath "$Output\markers.csv")
$inv=[Globalization.CultureInfo]::InvariantCulture
$epoch=[DateTimeOffset]::Parse('1970-01-01T00:00:00Z',$inv)
$temp=Join-Path $Output ('.timeline38-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
    foreach ($r in $captures) {
        $segment=$r.Segment
        if ($segment -cnotmatch '^(Manual[0-9]{1,6})-([0-9]{1,19})$') { continue }
        $scene=$Matches[1]
        $tick=$Matches[2]
        if ($r.Mode -ne $meta.CaptureMode -or $r.Status -ne 'Complete' -or $r.ManualComplete -ne 'True' -or
            $r.ManualEnded -ne 'True' -or $r.BenchmarkEligible -ne 'True' -or $r.Rows -notmatch '^[1-9][0-9]{0,6}$' -or
            @($captures | Where-Object Segment -eq $segment).Count -ne 1) { continue }
        $events=@($markers | Where-Object { $_.Scene -ceq $scene -and $_.StartQPC -eq $tick })
        $file=Join-Path $Output "$segment\capture-clock.txt"
        if ($events.Count -ne 2 -or $events[0].Event -ne 'Start' -or $events[1].Event -ne 'End' -or
            $events[0].Seconds -ne '180' -or $events[1].Seconds -ne '180' -or
            $events[0].Frequency -notmatch '^[1-9][0-9]{0,10}$' -or $events[1].Frequency -ne $events[0].Frequency -or
            $events[0].StartUTC -ne $events[1].StartUTC -or ![IO.File]::Exists($file)) {
            Write-Warning "Timeline $segment skipped because the markers are incomplete or ambiguous."
            continue
        }
        $clock=Get-Content -LiteralPath $file -Raw | ConvertFrom-StringData
        try {
            $qpc=[long]$tick
            $start=[DateTimeOffset]::Parse($events[0].StartUTC,$inv)
            $from=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
            $to=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        } catch {
            Write-Warning "Timeline $segment skipped because the clock could not be read."
            continue
        }
        if ($qpc -le 0 -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or
            $clock.Scene -cne $scene -or $start -ne $from -or ($to-$from).TotalSeconds -ne 180) {
            Write-Warning "Timeline $segment skipped because the marker and capture clocks disagree."
            continue
        }
        if (!('Patrick.Test57.Timeline38' -as [type])) {
            if ($PSVersionTable.PSVersion.Major -le 5) {
                Add-Type -Path "$PSScriptRoot\Timeline38.cs" -ReferencedAssemblies 'System.dll','System.Core.dll'
            } else {
                Add-Type -Path "$PSScriptRoot\Timeline38.cs"
            }
        }
        $status=[Patrick.Test57.Timeline38]::Build($Output,$temp,$segment,$qpc,[long]$events[0].Frequency,
            ($start-$epoch).TotalMilliseconds,[int]$r.Rows,$diagnostic)
        Write-Host $status
    }
    foreach ($name in $reports) {
        $from=Join-Path $temp "test57-$name.csv"
        if ([IO.File]::Exists($from)) { [IO.File]::Move($from,(Join-Path $Output "test57-$name.csv")) }
    }
} finally {
    foreach ($name in $reports) { [IO.File]::Delete((Join-Path $temp "test57-$name.csv")) }
    [IO.Directory]::Delete($temp)
}
