# PresentMon timestamps the start of Present. The runtime records the frame after it returns.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[switch]$ReferenceFields)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$status = Join-Path $Output 'status.txt'
$parts = @(Get-ChildItem -LiteralPath $Output -Directory | Where-Object Name -match '^Manual\d+-\d+$')
if (!$parts.Count) { return }
foreach ($file in 'markers.csv','continuous.csv') {
    if (!(Test-Path -LiteralPath "$Output\$file" -PathType Leaf)) {
        Add-Content -LiteralPath $status -Value "Manual frame diagnosis unavailable. Missing $file."
        return
    }
}
$flags = @(if (Test-Path "$Output\active-profile.txt") { Get-Content "$Output\active-profile.txt" })
$profiled = if ($flags -contains 'ProfileGpu=True') { $true } elseif ($flags -contains 'ProfileGpu=False') { $false }
$mode = ($flags -match '^CaptureMode=' | Select-Object -First 1) -replace '^CaptureMode=', ''
$exitInfo = @(if (Test-Path "$Output\capture-status.txt") { Get-Content "$Output\capture-status.txt" })
$normalExit = $exitInfo -contains 'PresentMonExit=0' -and $exitInfo -contains 'ForcedStop=False'
$marks = @(Import-Csv -LiteralPath "$Output\markers.csv")
$game = @(Import-Csv -LiteralPath "$Output\continuous.csv" | Where-Object {
    $_.Application -eq 'vodka.exe' -and $_.TimeInQPC -match '^\d{1,18}$'
} | Sort-Object { [long]$_.TimeInQPC })

# PresentMon's Present row closes the interval started by the previous
# call. Keep both API times, and flag (never censor) the AMD trigger.
$trigger = 0
foreach ($flag in $flags) {
    if ($flag -match '^TraceTriggerFrame=([0-9]+)$') { $trigger=[int]$Matches[1] }
}
$ordinal=0
foreach ($record in $game) {
    $ordinal++
    $record | Add-Member NoteProperty PatrickOrdinal $ordinal
}
$pmFields = 'MsBetweenDisplayChange','MsGPUBusy','MsGPUWait','MsGPULatency','MsGPUTime','MsCPUBusy','MsCPUWait','MsRenderPresentLatency','MsUntilDisplayed'
$timings = 'frame_us','present_call_us','submission_prepare_us','submission_pre_prepare_us','submission_wait_us',
    'heapfeed_us','pso_wait_us','residency_us','thin_wait_us','pacer_wait_us','reflex_wait_us','framegen_call_us'
$prep = 'prep_lists_us','prep_copy_us','prep_upload_us','prep_objects_us','prep_card_us','prep_close_us'
$deltas = $prep + @('mip_send_us','texture_drain_us','texture_flip_us','mip_burst_us','mip_ops','prep_settle_us','prep_submissions','prep_list_count','pressure_peer_wait_us','pressure_paging',
    'missing_mesh_pso','pso_build_us','shader_misses','mesh_batches','mesh_items','single_dispatch_clamps','multi_dispatch_clamps',
    'mesh_pending','mesh_terminal','mesh_missed_color','mesh_missed_depth','mesh_missed_groups','indirect_records_clipped',
    'hybrid_placed','hybrid_bytes','hybrid_growth_denied','hybrid_heap_failed','hybrid_placement_failed','hybrid_hold_failed','hybrid_budget_denied','hybrid_pressure_denied','hybrid_ram_denied','peer_new_count','peer_reuse_bytes','peer_pool_trim_bytes','ram_shader_read_us')
# Keep diagnostic-only lighting counters absent during Clean captures.
$schema = if ($flags -contains 'Generation=62') { 62 } elseif ($flags -contains 'Generation=61') { 61 } elseif ($flags -contains 'Generation=60') { 60 } elseif ($flags -contains 'Generation=59') { 59 } elseif ($flags -contains 'Generation=58') { 58 } elseif ($flags -contains 'Generation=57') { 57 } elseif ($flags -contains 'Generation=56') { 56 } elseif ($flags -contains 'Generation=55') { 55 } elseif ($flags -contains 'Generation=54') { 54 } elseif ($flags -contains 'Generation=53') { 53 } elseif ($flags -contains 'Generation=52') { 52 } elseif ($flags -contains 'Generation=51') { 51 } elseif ($flags -contains 'Generation=50') { 50 } elseif ($flags -contains 'Generation=49') { 49 } elseif ($flags -contains 'Generation=48') { 48 } elseif ($flags -contains 'Generation=47') { 47 } elseif ($flags -contains 'Generation=46') { 46 } elseif ($flags -contains 'Generation=45') { 45 } elseif ($flags -contains 'Generation=44') { 44 } elseif ($flags -contains 'Generation=43') { 43 } elseif ($flags -contains 'Generation=42') { 42 } elseif ($flags -contains 'Generation=41') { 41 } elseif ($flags -contains 'Generation=40') { 40 } elseif ($flags -contains 'Generation=39') { 39 } elseif ($flags -contains 'Generation=38') { 38 } elseif ($flags -contains 'Generation=37') { 37 } elseif ($flags -contains 'Generation=36') { 36 } elseif ($flags -contains 'Generation=35') { 35 } elseif ($flags -contains 'Generation=34') { 34 } elseif ($flags -contains 'Generation=33') { 33 } elseif ($flags -contains 'Generation=32') { 32 } elseif ($flags -contains 'Generation=31') { 31 } elseif ($flags -contains 'Generation=30') { 30 } elseif ($flags -contains 'Generation=29') { 29 } elseif ($flags -contains 'Generation=28') { 28 } elseif ($flags -contains 'Generation=27') { 27 } elseif ($flags -contains 'Generation=26') { 26 } elseif ($flags -contains 'Generation=25') { 25 } elseif ($flags -contains 'Generation=24') { 24 } elseif ($flags -contains 'Generation=23') { 23 } elseif ($flags -contains 'Generation=22') { 22 } elseif ($flags -contains 'Generation=21') { 21 } elseif ($flags -contains 'Generation=20') { 20 } elseif ($flags -contains 'Generation=19') { 19 } elseif ($flags -contains 'Generation=18') { 18 } elseif ($flags -contains 'Generation=17') { 17 } else { 16 }
$extra16 = @(& "$PSScriptRoot\Counters.ps1" -Generation $schema | Where-Object { $profiled -or ($_ -notlike 'flags_*' -and $_ -notlike 'geo16_*' -and $_ -notlike 'assets18_*' -and $_ -notmatch '^(assets20_(stable|gpu)|gather20_|assets21_|gather21_|assets22_|compute22_)') })
$deltas += $extra16
$columns = @('utc_ms','window','native_present_ok_total') + $timings + @($deltas | ForEach-Object { $_ + '_total' })
if ($schema -ge 17 -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output) {
    $native = $PatrickReport17.Frames
} else {
    $native = @(if (Test-Path -LiteralPath "$Output\native.csv") {
        Import-Csv -LiteralPath "$Output\native.csv" | Select-Object -Property $columns
    })
}
$fastFields = $null
if ($schema -ge 17 -and !$ReferenceFields) {
    try {
        if (!('Patrick.Test17.FrameFields' -as [type])) {
            Add-Type -Path "$PSScriptRoot\..\test17\FrameFields.cs" -ErrorAction Stop
        }
        $fastFields = [Patrick.Test17.FrameFields]::new($pmFields,$timings,$deltas,$prep)
    } catch {
        Write-Warning "Using PowerShell frame fields. $($_.Exception.Message)"
    }
}
if ($schema -ge 17 -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output) {
    $PatrickReport17.FrameFields = if ($fastFields) { 'Compiled' } else { 'PowerShell' }
}
# Index once. Preserve raw row order and refuse duplicate/ambiguous UTC stamps.
$byTime = @{}
for ($i = 0; $i -lt $native.Count; $i++) {
    if ($native[$i].utc_ms -notmatch '^\d{1,16}$') { continue }
    $key = [long]$native[$i].utc_ms
    if ($byTime.ContainsKey($key)) { $byTime[$key] = -1 } else { $byTime[$key] = $i }
}
function Read-PatrickMilliseconds($Value) {
    $n = 0.0
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float, $inv, [ref]$n) -and
        $n -ge 0 -and ![double]::IsInfinity($n) -and ![double]::IsNaN($n)) { return $n }
}

function Find-PatrickCompletion($Sample) {
    if ($null -eq $Sample.Api) { return 'Missing API time' }
    $target = $origin + $Sample.Time + $Sample.Api
    if ($target -lt $origin -or $target -ge $end) { return 'Outside manual window' }
    $center = [long][math]::Round($target)
    $index = $null
    for ($d = -3; $d -le 3; $d++) {
        $key = [long]($center + $d)
        if (!$byTime.ContainsKey($key) -or [math]::Abs($key - $target) -gt 3.0) { continue }
        if ($null -ne $index -or $byTime[$key] -lt 0) { return 'Ambiguous UTC' }
        $index = $byTime[$key]
    }
    if ($null -eq $index) { return 'No native row within 3 ms' }
    $n = $native[$index]
    if ([long]$n.utc_ms -lt $origin -or [long]$n.utc_ms -ge $end) { return 'Outside manual window' }
    if ($n.present_call_us -match '^\d+$' -and [math]::Abs([double]$n.present_call_us/1000 - $Sample.Api) -gt 3) {
        return 'Present duration mismatch'
    }
    return $index
}

function Get-PatrickPair($Frame) {
    if (!$native.Count) { return 'Missing native data' }
    if (!$Frame.Continuous) { return 'No adjacent present on this chain' }
    $current = Find-PatrickCompletion $Frame
    if ($current -is [string]) { return $current }
    $prior = Find-PatrickCompletion $Frame.Previous
    if ($prior -is [string]) { return "Previous present - $prior" }
    $a = $native[$prior]
    $b = $native[$current]
    if (!$b.window -or $b.window -ne $a.window) { return 'Native window changed or unknown' }
    if ($current -ne ($prior + 1) -or $a.native_present_ok_total -notmatch '^\d{1,18}$' -or
        $b.native_present_ok_total -notmatch '^\d{1,18}$' -or
        ([long]$b.native_present_ok_total - [long]$a.native_present_ok_total) -ne 1) { return 'Native sequence gap' }
    $elapsed = $Frame.Ms + $Frame.Api - $Frame.Previous.Api
    if ($b.frame_us -notmatch '^\d+$' -or $elapsed -le 0 -or [math]::Abs([double]$b.frame_us/1000 - $elapsed) -gt 3) {
        return 'Native interval missing or mismatched'
    }
    return $current
}

. "$PSScriptRoot\Deadlines.ps1"
$deadlines = [Collections.Generic.List[object]]::new()
$res16 = if (Test-Path -LiteralPath "$Output\resolution.csv") {
    Import-Csv -LiteralPath "$Output\resolution.csv" | Select-Object -First 1
}
$pin16 = $res16.Matched -eq 'True' -and $res16.FirstQueryPin -eq 'True' -and
    $res16.FirstInternal -eq '1920x1080' -and $res16.Internal -eq '1920x1080' -and $res16.Output -eq '1920x1080'
if ($schema -eq 62 -and $flags -notcontains 'Navi62=False') { $pin16=$false }
$summary = foreach ($part in $parts) {
    $label = $part.Name
    $scene,$keyQpc = $label -split '-'
    $events = @($marks | Where-Object { $_.Scene -eq $scene -and $_.StartQPC -eq $keyQpc })
    if ($events.Event -contains 'Cancel') { continue }
    $starts = @($events | Where-Object Event -eq 'Start')
    $date = [datetimeoffset]::MinValue
    if ($starts.Count -ne 1 -or $keyQpc -notmatch '^\d{1,18}$' -or $starts[0].Frequency -notmatch '^[1-9]\d{0,11}$' -or
        $starts[0].Seconds -ne '180' -or $starts[0].StartUTC -notmatch '(Z|[+-]\d\d:\d\d)$' -or
        ![datetimeoffset]::TryParse($starts[0].StartUTC,$inv,[Globalization.DateTimeStyles]::None,[ref]$date)) {
        Add-Content $status "$label missing or ambiguous manual clock. Frame diagnosis skipped."
        continue
    }
    $origin = ($date.UtcDateTime.Ticks - 621355968000000000L) / 10000.0
    $end = $origin + 180000.0
    $start = [long]$keyQpc
    $hz = [long]$starts[0].Frequency
    $stop = $start + 180*$hz
    $previous = @{}
    $intervals = @(foreach ($r in $game) {
        $q = [long]$r.TimeInQPC
        if ($q -lt $start -or $q -ge $stop -or !$r.SwapChainAddress -or $r.ProcessID -notmatch '^\d+$') { continue }
        $chain = "$($r.ProcessID)/$($r.SwapChainAddress)"
        $time = 1000.0*($q - $start)/$hz
        $api = Read-PatrickMilliseconds $r.MsInPresentAPI
        $dt = Read-PatrickMilliseconds $r.MsBetweenPresents
        $prev = $previous[$chain]
        $previous[$chain] = [pscustomobject]@{Time=$time;Api=$api}
        # Mirror the recorder's half-open slice and reject intervals crossing the start.
        if ($dt -le 0 -or $dt -gt $time) { continue }
        [pscustomobject]@{Chain=$chain;Raw=$r;Time=$time;Ms=$dt;Api=$api;Previous=$prev
            Continuous=($null -ne $prev -and [math]::Abs($time - $prev.Time - $dt) -le 0.05)}
    })
    if (!$intervals.Count) { Add-Content $status "$label has no valid manual intervals."; continue }
    $groups = @($intervals | Group-Object Chain | Sort-Object Count -Descending)
    $primary = @($groups[0].Group | Sort-Object Time)
    $ambiguous = $groups.Count -gt 1 -and $groups[0].Count -eq $groups[1].Count
    $times = [double[]]@($primary | ForEach-Object { $_.Ms })
    [array]::Sort($times)
    $count = $times.Length
    $peak = $times[-1]
    $total = ($times | Measure-Object -Sum).Sum
    $span = $primary[-1].Time - $primary[0].Time
    $gaps = @($primary | Where-Object { !$_.Continuous }).Count
    $ends = @($events | Where-Object Event -eq 'End')
    $finished = $ends.Count -eq 1 -and $ends[0].Seconds -eq '180' -and
        $ends[0].Frequency -eq $starts[0].Frequency -and $ends[0].StartUTC -eq $starts[0].StartUTC
    $complete = $normalExit -and $finished -and !$ambiguous -and !$gaps -and
        $span -ge 179000 -and [math]::Abs($span + $primary[0].Ms - $total) -lt 250
    $sceneFile = Join-Path $part.FullName 'scene-summary.csv'
    if (Test-Path -LiteralPath $sceneFile) {
        $score = Import-Csv -LiteralPath $sceneFile | Select-Object -First 1
        if ($score.Complete -ne 'True' -or $score.Frames -ne [string]$count) { $complete = $false }
    }
    if (!$complete) { Add-Content $status "$label incomplete or ambiguous frame coverage. Strict peak checks withheld." }
    $over80 = @($times | Where-Object { $_ -ge 80.0 }).Count
    $over100 = @($times | Where-Object { $_ -ge 100.0 }).Count
    $worst = $primary | Sort-Object Ms -Descending | Select-Object -First 1
    $alignedFrames = @(foreach ($f in $primary) {
        $index = if ($ambiguous) { 'Ambiguous swap chain' } else { Get-PatrickPair $f }
        $aligned = $index -is [int]
        $entry = [ordered]@{
            Band=$(if ($f.Ms -ge 100) { 'AtLeast100' } elseif ($f.Ms -ge 80) { '80ToUnder100' } else { 'Under80' })
            TimeInQPC=$f.Raw.TimeInQPC; OffsetMs=$f.Time; ProcessID=$f.Raw.ProcessID; SwapChainAddress=$f.Raw.SwapChainAddress
            MsBetweenPresents=$f.Raw.MsBetweenPresents; AtLeast80ms=($f.Ms -ge 80.0); AtLeast100ms=($f.Ms -ge 100.0)
            PreviousPresentMs=$f.Previous.Api; PresentOrdinal=$f.Raw.PatrickOrdinal
            NearTrace=($trigger -gt 0 -and [math]::Abs([int]$f.Raw.PatrickOrdinal-$trigger) -le 8)
            MsInPresentAPI=$f.Api; NativeMatch=$(if ($aligned) { 'Aligned' } else { $index })
            NativeUtcMs=$null; NativeWindow=$null; ClockErrorMs=$null; PrepComplete=$null
        }
        if ($aligned) {
            $a = $native[$index-1]
            $b = $native[$index]
            $entry.NativeUtcMs = $b.utc_ms
            $entry.NativeWindow = $b.window
            $entry.ClockErrorMs = [math]::Round([long]$b.utc_ms - ($origin + $f.Time + $f.Api), 3)
        }
        if ($fastFields) {
            if ($aligned) { $fastFields.Fill($entry,$f.Raw,$a,$b) }
            else { $fastFields.Fill($entry,$f.Raw,$null,$null) }
        } else {
            foreach ($field in $pmFields) { $entry[$field] = Read-PatrickMilliseconds $f.Raw.$field }
            foreach ($field in $timings) { $entry[$field] = $null }
            foreach ($field in $deltas) { $entry[$field+'_delta'] = $null }
            if ($aligned) {
                foreach ($field in $timings) { if ($b.$field -match '^\d+$') { $entry[$field] = $b.$field } }
                if ($profiled -or $flags -contains 'Generation=16' -or $schema -ge 17) {
                    $entry.PrepComplete = $true
                    foreach ($field in $deltas) {
                        $key = $field + '_total'
                        if ($a.$key -match '^\d{1,18}$' -and $b.$key -match '^\d{1,18}$' -and [long]$b.$key -ge [long]$a.$key) {
                            $entry[$field+'_delta'] = [long]$b.$key - [long]$a.$key
                        } elseif ($field -in $prep) { $entry.PrepComplete = $false }
                    }
                }
            }
        }
        [pscustomobject]$entry
    })
    # Compare ordinary and late intervals on the same drive. Each median
    # reports its own denominator. CPU and GPU measurements can overlap.
    if ($schema -in 30,31,32,33,34 -and $profiled -and $mode -eq 'Diagnostic') {
        try { & "$PSScriptRoot\..\test$schema\Controls.ps1" $alignedFrames $part.FullName ([bool]$complete) }
        catch { Add-Content $status "Direct controls unavailable. $($_.Exception.Message)" }
    }
    $stats=foreach ($group in ($alignedFrames | Group-Object Band)) {
        $members=$group.Group
        $row=[ordered]@{Band=$group.Name; Frames=$members.Count; CompleteDrive=$complete
            NativeMatches=@($members | Where-Object NativeMatch -eq 'Aligned').Count}
        foreach ($name in 'MsBetweenPresents','MsGPUBusy','MsCPUBusy','MsInPresentAPI','submission_prepare_us',
            'submission_wait_us','pso_wait_us','residency_us','mesh_items_delta','prep_lists_us_delta',
            'prep_copy_us_delta','prep_upload_us_delta','prep_objects_us_delta','prep_card_us_delta','prep_close_us_delta','mip_send_us_delta','texture_drain_us_delta','texture_flip_us_delta','mip_burst_us_delta','mip_ops_delta','PreviousPresentMs','MsBetweenDisplayChange') {
            $v=[double[]]@(foreach ($member in $members) {
                if ($null -ne $member.$name -and [string]$member.$name -ne '') { [double]$member.$name }
            })
            $row[$name+'_samples']=$v.Length
            $row[$name+'_median']=if ($v.Length) {
                [array]::Sort($v)
                $mid=$v.Length -shr 1
                if ($v.Length % 2) { $v[$mid] } else { ($v[$mid-1]+$v[$mid])/2.0 }
            }
        }
        # Rare events disappear in medians. Count affected intervals and
        # measurable intervals within each band, including zero-event samples.
        foreach ($event in ($extra16 + @('missing_mesh_pso','mesh_pending','mesh_terminal','mesh_missed_groups',
            'pso_build_us','hybrid_bytes','hybrid_growth_denied','hybrid_heap_failed','hybrid_placement_failed',
            'hybrid_hold_failed','hybrid_pressure_denied','hybrid_budget_denied','hybrid_ram_denied',
            'peer_new_count','peer_pool_trim_bytes','ram_shader_read_us'))) {
            $key=$event+'_delta'
            $known=0
            $hit=0
            foreach ($m in $members) {
                if ($null -eq $m.$key) { continue }
                $known++
                if ($m.$key -gt 0) { $hit++ }
            }
            $row[$event+'_observed']=$known
            $row[$event+'_affected']=if ($known) { $hit }
            $row[$event+'_pct']=if ($known) { [math]::Round(100.0*$hit/$known,3) }
        }
        $measuredMips=@($members | Where-Object { $null -ne $_.mip_send_us_delta })
        $row.MipMeasured=$measuredMips.Count
        $row.MipBursts5ms=if ($measuredMips.Count) {
            @($measuredMips | Where-Object { [long]$_.mip_send_us_delta -ge 5000 }).Count
        }
        [pscustomobject]$row
    }
    $stats | Export-Csv -LiteralPath "$($part.FullName)\frame-bands.csv" -NoTypeInformation -Encoding UTF8
    $display=[double[]]@($alignedFrames | ForEach-Object { if ($_.MsBetweenDisplayChange -gt 0) { $_.MsBetweenDisplayChange } })
    [array]::Sort($display)
    $usable=$complete -and $display.Length -eq $count
    $work16=if (Test-Path -LiteralPath "$($part.FullName)\workload-summary.csv") {
        Import-Csv -LiteralPath "$($part.FullName)\workload-summary.csv" | Select-Object -First 1
    }
    $budget16=@{
        Intervals=[double[]]@($primary | ForEach-Object { $_.Ms }); Sorted=$times
        Complete=$complete; Workload=$work16; Segment=$label; Mode=$mode; Gaps=$gaps
        NativePin=$pin16; DisplayComplete=$usable
    }
    foreach ($deadline in (Get-PatrickDeadlines16 @budget16)) { $deadlines.Add($deadline) }
    $pacingFields=@(
        'OffsetMs','PresentOrdinal','MsBetweenPresents','MsBetweenDisplayChange','PreviousPresentMs',
        'MsInPresentAPI','MsGPUBusy','MsGPUWait','NearTrace','NativeMatch',
        'submission_prepare_us','prep_lists_us_delta','prep_upload_us_delta','mip_send_us_delta','texture_drain_us_delta',
        'texture_flip_us_delta','mip_burst_us_delta','mip_ops_delta','submission_wait_us','missing_mesh_pso_delta',
        'pso_build_us_delta','mesh_pending_delta','mesh_terminal_delta','mesh_missed_color_delta','mesh_missed_depth_delta',
        'mesh_missed_groups_delta','indirect_records_clipped_delta','hybrid_placed_delta','hybrid_bytes_delta','hybrid_growth_denied_delta',
        'hybrid_heap_failed_delta','hybrid_placement_failed_delta','hybrid_hold_failed_delta','hybrid_budget_denied_delta','hybrid_pressure_denied_delta',
        'hybrid_ram_denied_delta','peer_new_count_delta','peer_reuse_bytes_delta','peer_pool_trim_bytes_delta','ram_shader_read_us_delta'
    ) + @($extra16 | ForEach-Object { $_+'_delta' })
    $pacingPath = Join-Path $part.FullName 'pacing.csv'
    if ($fastFields) {
        [Patrick.Test17.FrameFields]::Project($alignedFrames,$pacingFields) |
            Export-Csv -LiteralPath $pacingPath -NoTypeInformation -Encoding UTF8
    } else {
        $alignedFrames | Select-Object -Property $pacingFields |
            Export-Csv -LiteralPath $pacingPath -NoTypeInformation -Encoding UTF8
    }
    # Mip preparation is included in worker timing and may overlap GPU work.
    $bursts=@($alignedFrames | Where-Object {
        $_.NativeMatch -eq 'Aligned' -and $null -ne $_.mip_send_us_delta -and [long]$_.mip_send_us_delta -ge 5000
    })
    $burstPath=Join-Path $part.FullName 'streaming-bursts.csv'
    if ($bursts.Count) {
        $bursts | Sort-Object { [long]$_.mip_send_us_delta } -Descending |
            Select-Object -Property $pacingFields |
            Export-Csv -LiteralPath $burstPath -NoTypeInformation -Encoding UTF8
    } elseif (Test-Path -LiteralPath $burstPath -PathType Leaf) {
        Remove-Item -LiteralPath $burstPath -Force
    }
    $spikes = @($alignedFrames | Where-Object { $_.AtLeast80ms -or $_.TimeInQPC -eq $worst.Raw.TimeInQPC })
    $spikes | Sort-Object { [double]$_.MsBetweenPresents } -Descending |
        Export-Csv -LiteralPath "$($part.FullName)\peak-frames.csv" -NoTypeInformation -Encoding UTF8
    $matched = @($spikes | Where-Object NativeMatch -eq 'Aligned').Count
    $withPrep = if ($profiled -or $flags -contains 'Generation=16' -or $schema -ge 17) { @($spikes | Where-Object { $_.PrepComplete -eq $true }).Count }
    if ($matched -lt $spikes.Count -or ($withPrep -lt $matched)) {
        Add-Content $status "$label aligned $matched of $($spikes.Count) selected intervals. Blank timings or counters are unavailable."
    }
    [pscustomobject]@{
        DisplaySamples=$display.Length; DisplayComplete=$usable
        DisplayP99ms=$(if ($usable) { $display[[int][math]::Ceiling(0.99*$count)-1].ToString('G17',$inv) })
        DisplayPeakMs=$(if ($usable) { $display[-1].ToString('G17',$inv) })
        DisplayAtLeast100=$(if ($usable) { @($display | Where-Object { $_ -ge 100 }).Count })
        TraceWindowIntervals=@($alignedFrames | Where-Object NearTrace -eq $true).Count
        Segment=$label; CaptureMode=$mode; ProfileGpu=$profiled; Chain=$primary[0].Chain; Frames=$count; Complete=$complete
        MeanMs=($total/$count).ToString('G17',$inv); P99ms=$times[[int][math]::Ceiling(0.99*$count)-1].ToString('G17',$inv)
        PeakMs=$peak.ToString('G17',$inv); AtLeast80ms=$over80; AtLeast100ms=$over100
        Below80ms=$(if ($complete) { $peak -lt 80.0 }); Below100ms=$(if ($complete) { $peak -lt 100.0 })
        SelectedFrames=$spikes.Count; NativeMatches=$matched; WithPrepDeltas=$withPrep; Gaps=$gaps
    }
}
if ($deadlines.Count) { $deadlines | Export-Csv -LiteralPath "$Output\test16-deadlines.csv" -NoTypeInformation -Encoding UTF8 }
if ($summary) { $summary | Export-Csv -LiteralPath "$Output\test16-peaks.csv" -NoTypeInformation -Encoding UTF8 }
