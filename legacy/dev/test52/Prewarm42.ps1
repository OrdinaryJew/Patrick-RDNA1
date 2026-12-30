# Compare the Test 41 hitch key and any other active build or draw wait.
# The lifecycle covers manual windows only. Ready at use does not prove the
# PSO was compiled during startup. A worker interval is not time saved.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$target='e5392adb22c6aabd8ab70f8a298aace5'
$report=Join-Path $Output 'test52-prewarm.csv'
Assert-PlainPath $report
if ([IO.File]::Exists($report)) { [IO.File]::Delete($report) }

function Read-Small42([string]$Path,[long]$Limit) {
    Assert-PlainPath $Path
    $file=[IO.FileInfo]::new($Path)
    if ($file.Exists -and $file.Length -and $file.Length -le $Limit) { Import-Csv -LiteralPath $Path }
}
$caps=@(Read-Small42 "$Output\test52-capture.csv" 1MB)
if (!$caps.Count -or $caps.Count -gt 16) { return }
$windows=@{}
foreach ($cap in $caps) {
    $id=$cap.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z' -or $windows.ContainsKey($id)) { return }
    $clock="$Output\$id\capture-clock.txt"
    Assert-PlainPath $clock
    if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) { return }
    $timing=[IO.File]::ReadAllText($clock) | ConvertFrom-StringData
    if ($timing.Scene -cne $id.Split('-')[0] -or $timing.Marked -ne 'True') { return }
    $start=[DateTimeOffset]::Parse($timing.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
    $end=[DateTimeOffset]::Parse($timing.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
    if ($end -le $start -or ($end-$start).TotalSeconds -gt 180) { return }
    foreach ($w in $windows.Values) { if ($w.Start -lt $end -and $w.End -gt $start) { return } }
    $windows[$id]=@{ Start=$start; End=$end; Waits=@{} }
}

# Match only emitted native stall records. Wrapped ANSI output is normal on
# Windows. A timestamp from the next event cannot complete a torn message.
$log=Get-ChildItem -LiteralPath $Output -File -Filter 'larp-*.log' | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
$haveLog=$false
if ($log -and $log.Length -gt 0 -and $log.Length -le 64MB) {
    Assert-PlainPath $log.FullName
    $haveLog=$true
    $pattern='\A(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,7})?Z)\s+INFO\s+larp_gpu::pipeline::make:\s+'+
        'pipeline:\s+stall\s+on\s+draw/dispatch\s+ms=([0-9]{1,7})\s+kind="([a-z_]+)"\s+rts=\d+\s+'+
        'made_here=(?:false|true)\s+frame=(\d{1,16})\s+being_made=\d+\s+shaders=\[[^\]]{0,1024}\]\s+'+
        'key=([a-f0-9]{32})\s+prior_draw=(true|false)\s+tier=(\d{1,3})\s+warmed=(true|false)\b'
    foreach ($hit in (Select-String -LiteralPath $log.FullName -SimpleMatch -CaseSensitive -Pattern 'pipeline: stall' -Context 0,9)) {
        $text=($hit.Line+' '+($hit.Context.PostContext -join ' ')) -replace '\x1b\[[0-9;]*m',''
        if (!($text -cmatch $pattern)) { continue }
        $when=[DateTimeOffset]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)
        $wait=[int]$Matches[2]; $frame=$Matches[4]; $key=$Matches[5]
        foreach ($w in $windows.Values) {
            if ($when -lt $w.Start -or $when -ge $w.End) { continue }
            if (!$w.Waits.ContainsKey($key)) { $w.Waits[$key]=@{Frames=@{};Samples=0;Peak=-1} }
            $event=$w.Waits[$key]
            $event.Samples++
            $event.Frames[$frame]=$true
            # Multiple waiting threads may report one frame. Keep the
            # longest single wait, never sum overlapping durations.
            if ($wait -gt $event.Peak) {
                $event.Peak=$wait; $event.Frame=$frame; $event.Kind=$Matches[3]
                $event.Prior=$Matches[6]; $event.Tier=$Matches[7]; $event.Warmed=$Matches[8]
            }
        }
    }
}
$present=@{}
foreach ($p in (Read-Small42 "$Output\test52-stall-events.csv" 4MB)) {
    if ($windows.ContainsKey([string]$p.Segment) -and $p.PresentOrdinal -cmatch '\A[0-9]{1,16}\z' -and
        $p.FrameMs -cmatch '\A[0-9]{1,6}(\.\d{1,20})?\z') {
        $present["$($p.Segment)/$($p.PresentOrdinal)"]=$p.FrameMs
    }
}
$rows=foreach ($cap in $caps) {
    $id=$cap.Segment
    $win=$windows[$id]
    $first=$win.Start.ToUnixTimeMilliseconds()*1000
    $last=$win.End.ToUnixTimeMilliseconds()*1000
    $life=@{}
    $observed=@(Read-Small42 "$Output\$id\pipeline-lifecycle.csv" 16MB)
    foreach ($row in $observed) {
        $key=$row.Pipeline
        if ($key -cnotmatch '\A[0-9a-f]{32}\z' -or $life.ContainsKey($key)) { return }
        foreach ($field in 'PreloadUs','BeginUs','CompleteUs','ReadyAtUseUs','FailedUs') {
            $us=$row.$field
            if ($us -and ($us -cnotmatch '\A[1-9][0-9]{0,17}\z' -or [long]$us -lt $first -or [long]$us -ge $last)) { return }
        }
        $life[$key]=$row
    }
    $keys=@($target)+@($win.Waits.Keys)+@($life.Keys)
    foreach ($key in ($keys | Sort-Object -Unique)) {
        $l=$life[$key]
        $e=$win.Waits[$key]
        if ($key -cne $target -and !$e -and !$l.BeginUs -and !$l.CompleteUs -and !$l.FailedUs) { continue }
        $worker=$null
        $state=if ($l.FailedUs) { 'Failed' }
            elseif ($l.BeginUs -and [long]$l.CompleteUs -gt [long]$l.BeginUs) {
                $worker=([long]$l.CompleteUs-[long]$l.BeginUs)/1000.0
                'Built during capture'
            } elseif ($l.BeginUs -or $l.CompleteUs) { 'Partial build evidence' }
            elseif ($l.ReadyAtUseUs) { 'Ready at use, no build observed' }
            elseif ($e) { 'Draw wait without build timing' }
            elseif ($l) { 'Other lifecycle event' }
            elseif (!$observed.Count) { 'Lifecycle unavailable' }
            else { 'Not observed' }
        [pscustomobject][ordered]@{
            Segment=$id; Pipeline=$key; Test41HitchKey=($key -ceq $target); Lifecycle=$state
            ReadyAtUse=[bool]$l.ReadyAtUseUs; PreloadInCapture=[bool]$l.PreloadUs; WorkerBuildMs=$worker
            RuntimeLogChecked=$haveLog; WaitMessages=$(if ($haveLog) { [int]$e.Samples })
            UniqueWaitFrames=$(if ($haveLog) { $e.Frames.Count })
            LongestDrawWaitMs=$e.Peak; WaitFrame=$e.Frame; SameOrdinalPresentMs=$present["$id/$($e.Frame)"]
            Kind=$e.Kind; PriorDraw=$e.Prior; Tier=$e.Tier; WarmedAtWait=$e.Warmed
        }
    }
}
if ($rows) {
    $rows | Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8
    foreach ($r in $rows) {
        if (!$r.Test41HitchKey) { continue }
        $note=if ($r.LongestDrawWaitMs) { "    Longest recorded draw wait $($r.LongestDrawWaitMs) ms" } else { '' }
        Write-Host "Patrick Pipeline    $($r.Segment)    Test 41 hitch key    $($r.Lifecycle)$note"
    }
}
