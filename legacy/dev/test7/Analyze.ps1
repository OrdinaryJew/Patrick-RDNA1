# Keep observed FPS separate from GPU timings and from release qualification.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
$profile = Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
# Early T12 labels included the capture mode in the scene. Separate it
# before selecting targets, including when reviewing historical reports.
if ($profile.Generation -in '12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $profile.Scene -match '^(\w+) - (Clean|Diagnostic|AMD Profile)$') {
    $profile.Scene=$Matches[1]
    $profile.CaptureMode=$Matches[2]
}
$res = Import-Csv -LiteralPath "$Output\resolution.csv"
$native = $res.Matched -eq 'True' -and $res.Internal -eq '1920x1080' -and $res.Output -eq '1920x1080'
$fsr62 = $profile.Generation -eq '62' -and $profile.Navi62 -eq 'True'
$accepted62 = $false
$log = Get-ChildItem -LiteralPath $Output -Filter 'larp-*.log' -File | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
$capture = @{}
if (Test-Path -LiteralPath "$Output\capture-status.txt") {
    $capture = Get-Content -LiteralPath "$Output\capture-status.txt" -Raw | ConvertFrom-StringData
}
$events = @{}
if ($log) {
    $body = (Get-Content -LiteralPath $log.FullName -Raw) -replace '\x1b\[[0-9;]*m',''
    # Keep evidence even if the process exited before PresentMon captured a frame.
    $sizes = [regex]::Matches($body,'renders\s+at\s+(\d+x\d+)\s+of\s+a\s+(\d+x\d+)\s+output')
    $pairs = @($sizes | ForEach-Object { "$($_.Groups[1].Value) -> $($_.Groups[2].Value)" } | Select-Object -Unique)
    $generation = if ($profile.Generation -in '8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { [int]$profile.Generation } else { 7 }
    $pinned = $body -match "Patrick\s+Test\s+$generation\s+native\s+sizing\s+from\s+first\s+query"
    # This specific T37 package retained the T36 sizing log label. Accept it
    # only before the first render and only for a single native size throughout.
    if (!$pinned -and $generation -eq 37 -and $native -and
        $profile.Native -eq '44870b6cbb33ce272437b33b2734ea8b279f78a1' -and
        $profile.RuntimeHash -eq '68e1a8937a593608a57de5cc64191d66222bd91ddca8aa5c71ee6ac5885a0df3' -and
        $pairs.Count -eq 1 -and $pairs[0] -eq '1920x1080 -> 1920x1080') {
        $markers = [regex]::Matches($body,'Patrick\s+Test\s+(\d+)\s+native\s+sizing\s+from\s+first\s+query')
        $pinned = $markers.Count -eq 1 -and $markers[0].Groups[1].Value -eq '36' -and $markers[0].Index -lt $sizes[0].Index
        if ($pinned) { $res | Add-Member NoteProperty SizingLabel 'Test 36 (verified Test 37 package)' -Force }
    }
    # This specific T25 package retained the T24 sizing log label. Accept it
    # only before the first render and only for a single native size throughout.
    if (!$pinned -and $generation -eq 25 -and $native -and
        $profile.Native -eq '3b1382558f8636e662f3db39364791e27c37e37e' -and
        $profile.RuntimeHash -eq '12f52dbe6ed4194ddfacf88ed662c1ab4b154f7604f6cb80e9932229c3b7458b' -and
        $pairs.Count -eq 1 -and $pairs[0] -eq '1920x1080 -> 1920x1080') {
        $markers = [regex]::Matches($body,'Patrick\s+Test\s+(\d+)\s+native\s+sizing\s+from\s+first\s+query')
        $pinned = $markers.Count -eq 1 -and $markers[0].Groups[1].Value -eq '24' -and $markers[0].Index -lt $sizes[0].Index
        if ($pinned) { $res | Add-Member NoteProperty SizingLabel 'Test 24 (verified Test 25 package)' -Force }
    }
    # This specific T28 package retained the T27 sizing log label. Accept it
    # only before the first render and only for a single native size throughout.
    if (!$pinned -and $generation -eq 28 -and $native -and
        $profile.Native -eq '0901c62c272ceaee2e71164bd8f62a645374da04' -and
        $profile.RuntimeHash -eq '8c593e3633c8264bff10f7f1cf4b171a3ef636290bf5eb07cfdb83e99211f2c4' -and
        $pairs.Count -eq 1 -and $pairs[0] -eq '1920x1080 -> 1920x1080') {
        $markers = [regex]::Matches($body,'Patrick\s+Test\s+(\d+)\s+native\s+sizing\s+from\s+first\s+query')
        $pinned = $markers.Count -eq 1 -and $markers[0].Groups[1].Value -eq '27' -and $markers[0].Index -lt $sizes[0].Index
        if ($pinned) { $res | Add-Member NoteProperty SizingLabel 'Test 27 (verified Test 28 package)' -Force }
    }
    $res | Add-Member NoteProperty FirstQueryPin $pinned -Force
    $res | Add-Member NoteProperty FirstInternal $(if ($sizes.Count) { $sizes[0].Groups[1].Value } else { 'unknown' }) -Force
    $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
    if ($body -match 'larp: unhandled exception (0x[\da-f]+) at ([\w.-]+\+0x[\da-f]+)') {
        Add-Content "$Output\status.txt" "EXCEPTION: $($Matches[1]) at $($Matches[2]). Excluded from scoring."
        $res.Matched = 'False'
        $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
        return
    }
    if ($profile.Scene -eq 'StartupCheck') {
        Add-Content "$Output\status.txt" "Startup check only. Observed $($pairs -join ', '). Excluded from scoring."
        $res.Matched = 'False'
        $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
        return
    }
    if ($fsr62) {
        # Equal input and output sizes alone cannot distinguish FSR from the game's fallback.
        $ok62 = $body -match 'Patrick\s+Test\s+62\s+FSR\s+accepted\s+1280x720\s+to\s+1920x1080\b'
        $bad62 = $body -match 'Patrick\s+Test\s+62\s+FSR\s+dispatch\s+mismatch' -or
            $body -match 'Patrick\s+Test\s+\d+\s+native\s+sizing\s+from\s+first\s+query'
        $accepted62 = $ok62 -and !$bad62 -and $profile.FrameGeneration62 -eq 'Off' -and
            $res.Matched -eq 'True' -and $res.Internal -eq '1280x720' -and $res.Output -eq '1920x1080' -and
            $pairs.Count -eq 1 -and $pairs[0] -eq '1280x720 -> 1920x1080'
        $native = $false
        $res.Matched = [string]$accepted62
        $res | Add-Member NoteProperty FsrDispatchSeen $ok62 -Force
        $res | Add-Member NoteProperty FsrQualityVerified $accepted62 -Force
        $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
        if (!$accepted62) { Add-Content "$Output\status.txt" 'FSR Quality unconfirmed. Check upscaler messages and render sizes.' }
    } elseif (!$native -or $pairs.Count -ne 1 -or $pairs[0] -ne '1920x1080 -> 1920x1080' -or !$pinned -or
        ($generation -eq 62 -and ($profile.Navi62 -ne 'False' -or $body -match 'Patrick\s+Test\s+62\s+FSR\s+accepted'))) {
        $native = $false
        $res.Matched = 'False'
        $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
        Add-Content "$Output\status.txt" "CHECK SIZE: expected a pinned native session, first query pin=$pinned ($($pairs -join ', '))"
    }
    $pattern = 'Patrick\s+pipeline\s+segment=(\d+)\s+us=(\d+)\s+phase="?([a-z_]+)"?\s+key=([0-9a-f]{32})'
    foreach ($hit in [regex]::Matches($body,$pattern)) {
        $id = $hit.Groups[1].Value
        $key = $hit.Groups[4].Value
        if (!$events.ContainsKey($id)) { $events[$id] = @{} }
        if (!$events[$id].ContainsKey($key)) { $events[$id][$key] = @{} }
        $events[$id][$key][$hit.Groups[3].Value] = [long]$hit.Groups[2].Value
    }
}
if (!$log -and $profile.Generation -eq '62') {
    $native=$false
    $res.Matched='False'
    $res | Export-Csv "$Output\resolution.csv" -NoTypeInformation
    Add-Content "$Output\status.txt" 'Missing renderer log. Display mode unverified.'
}
function Get-Delay($Row,$From,$To) {
    if ($Row[$From] -and $Row[$To] -ge $Row[$From]) { [math]::Round(($Row[$To]-$Row[$From])/1000.0,3) }
}
$eleven=$profile.Generation -in '11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62'
$ten=$profile.Generation -in '10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62'
$requiredSeconds=if ($ten) { 162 } else { 270 }
$requiredSamples=if ($ten) { 150 } else { 250 }
$requiredWindows=if ($ten) { 18 } else { 29 }
$target = switch ($profile.Scene) { Driving { if ($profile.Generation -in '16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { 60 } elseif ($ten) { 1000.0/60 } elseif ($profile.Generation -in '8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { 15 } else { 20 } } Quiet { 30 } default { 0 } }
$summary = foreach ($dir in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')) {
    if ($dir.Name -notmatch '^Manual\d+-(\d+)$') { continue }
    $id = $Matches[1]
    $path = $dir.FullName
    if (!(Test-Path -LiteralPath "$path\scene-summary.csv")) { continue }
    $s = Import-Csv -LiteralPath "$path\scene-summary.csv"
    $w = if (Test-Path -LiteralPath "$path\workload-summary.csv") { Import-Csv -LiteralPath "$path\workload-summary.csv" }
    $gpu = if (Test-Path -LiteralPath "$path\gpu-summary.csv") { Import-Csv -LiteralPath "$path\gpu-summary.csv" }
    if (!(Test-Path -LiteralPath "$path\capture-clock.txt")) {
        Add-Content "$Output\status.txt" "INCOMPLETE: missing manual clock for $($dir.Name)"
        continue
    }
    $clock = Get-Content -LiteralPath "$path\capture-clock.txt" -Raw | ConvertFrom-StringData
    $start = ([DateTimeOffset]::Parse($clock.CaptureStartUTC)).ToUnixTimeMilliseconds()*1000
    $end = ([DateTimeOffset]::Parse($clock.CaptureEndUTC)).ToUnixTimeMilliseconds()*1000
    $keys = if ($events.ContainsKey($id)) { $events[$id].Keys }
    $rows = @(foreach ($key in $keys) {
        $r = $events[$id][$key]
        foreach ($phase in @($r.Keys)) {
            if ($r[$phase] -lt $start -or $r[$phase] -ge $end) { $r.Remove($phase) }
        }
        if (!$r.Count) { continue }
        [pscustomobject]@{
            Pipeline=$key; BindUs=$r.bind; PreloadUs=$r.preload; RequestedUs=$r.requested
            QueuedUs=$r.queued; MakingUs=$r.making; BeginUs=$r.begin; CompleteUs=$r.complete
            ReadyAtUseUs=$r.ready_at_use; FailedUs=$r.failed
            BindToBeginMs=Get-Delay $r bind begin
            BuildMs=Get-Delay $r begin complete
            CompleteToUseMs=Get-Delay $r complete ready_at_use
        }
    })
    if ($rows.Count) { $rows | Sort-Object Pipeline | Export-Csv "$path\pipeline-lifecycle.csv" -NoTypeInformation }
    $windows = @()
    if (Test-Path -LiteralPath "$path\frame-windows.csv") {
        $windows = @(Import-Csv "$path\frame-windows.csv" | Where-Object { $_.Complete -eq 'True' -and $_.FPS })
    }
    $slow = @($windows | Where-Object { [double]$_.FPS -lt $target }).Count
    $frameCoverage = @($windows | Select-Object -ExpandProperty StartSecond -Unique).Count
    $enough = $s.Complete -eq 'True' -and [double]$s.SampledSeconds -ge $requiredSeconds -and $s.MinHeadroomMiB -match '^-?\d+([.]\d+)?$'
    if ($ten) {
        $enough=$enough -and $clock.RequestedSeconds -eq '180' -and $s.Over60ms -match '^\d+$' -and
            $s.PeakFrameMs -match '^\d+(\.\d+)?$' -and $s.MissingMs -match '^0(\.0+)?$'
        $native=$native -and $res.FirstInternal -eq '1920x1080' -and $res.FirstQueryPin -eq 'True'
    }
    if ($eleven) { $enough = $enough -and $s.MeanWithin60 -in 'True','False' }
    $clean = $w.DiagnosticCounters -eq 'True' -and $w.indirect_records_clipped -eq '0' -and
        $capture.ForcedStop -eq 'False' -and $capture.PresentMonExit -eq '0' -and
        $profile.ProfileGpu -eq 'False' -and $profile.TraceBindings -eq 'False' -and
        $w.Checks -eq 'OK' -and [int]$w.ObsKnownSamples -ge $requiredSamples
    $verdict = if ($fsr62 -and !$accepted62) { 'FSR Quality unconfirmed' }
        elseif ($fsr62 -and (!$enough -or !$clean -or $frameCoverage -lt $requiredWindows -or !$s.Worst30sFPS)) { 'FSR Quality review only' }
        elseif ($fsr62) { 'FSR Quality only, exclude from native comparison' }
        elseif (!$native) { 'Check resolution' } elseif (!$enough -or !$target -or $frameCoverage -lt $requiredWindows -or !$s.Worst30sFPS) { 'Review' }
        elseif ($profile.Generation -in '15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $profile.ProfileGpu -eq 'False' -and $w.Checks -and $w.Checks -ne 'OK') { "Review Clean capture - $($w.Checks)" }
        elseif (!$clean) { 'Diagnostic only' }
        elseif ($eleven -and $profile.Scene -eq 'Driving') {
            if ($profile.Generation -in '13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $s.PeakBelow100ms -notin 'True','False') { 'Review peak data' }
            elseif ($profile.Generation -in '13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $s.PeakBelow100ms -ne 'True') { 'Peak at or above 100 ms' }
            elseif ($s.MeanWithin60 -ne 'True') { 'Above 60 ms mean' }
            elseif ([double]$s.MinHeadroomMiB -lt 1024) { 'Mean met, below VRAM margin' }
            elseif ($profile.Generation -in '16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { '60 ms milestone met. Check 60 FPS timing separately.' }
            else { 'Mean and margin met. Verify visuals and pacing.' }
        }
        elseif (($ten -and [long]$s.Over60ms -gt 0) -or $slow -or [double]$s.MinHeadroomMiB -lt 1024 -or [double]$s.Worst30sFPS -lt $target -or [double]$s.AverageFPS -lt $target) { 'Below target' }
        else { 'Meets measured thresholds. Verify visuals and pacing.' }
    [pscustomobject]@{
        PeakBelow80ms=$s.PeakBelow80ms; PeakBelow100ms=$s.PeakBelow100ms
        AtLeast80ms=$s.AtLeast80ms; AtLeast100ms=$s.AtLeast100ms; Mode=$profile.CaptureMode
        Profile=$profile.Trial; Scene=$profile.Scene; Segment=$dir.Name; Internal=$res.Internal; Output=$res.Output
        MeanWithin60=$s.MeanWithin60; PeakFrameMs=$s.PeakFrameMs; MeanFrameMs=$s.MeanFrameMs; Over60ms=$s.Over60ms; Within60msPct=$s.Within60msPct
        AverageFPS=$s.AverageFPS; Worst30sFPS=$s.Worst30sFPS; Low1PctFPS=$s.SlowestOnePctFPS
        Worst1sFPS=$s.Worst1sFPS; Peak1sFPS=$s.Peak1sFPS; GPUHeavyFPS=$s.GPUHeavyFPS
        GpuBusyPct=$s.GpuBusyPct; Over100ms=$s.Over100ms; SampledSeconds=$s.SampledSeconds
        P99ms=$s.P99ms; MinHeadroomMiB=$s.MinHeadroomMiB; TargetFPS=$target
        Complete10sWindows=$frameCoverage; BelowTarget10sWindows=$slow
        Slots=$w.RingSlots; IndexKiB=$w.SlotCompactKiB; FullPerFrame=$w.ring_full_conflict_per_frame
        CapacityFallbacksPerFrame=$w.compact_too_large_per_frame; Clipped=$w.indirect_records_clipped
        MeshChecks=$w.Checks; RequestedModel=$w.MeshValidation
        RecordedKeys=$rows.Count; MeshMisses=$w.missing_mesh_pso; GpuTiming=$gpu.TimingStatus; Status=$verdict
    }
}
if ($summary) { $summary | Export-Csv "$Output\test$($profile.Generation)-summary.csv" -NoTypeInformation }
