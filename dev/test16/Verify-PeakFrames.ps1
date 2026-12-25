# Synthetic clocks and counters. No dependency on a game, GPU or existing recordings.
param([switch]$Compare17)
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP ('Patrick Peak Frames ' + [guid]::NewGuid().ToString('N'))
try {
    $first = 'Manual01-10000000'
    $second = 'Manual02-1820000000'
    $third = 'Manual03-3630000000'
    foreach ($part in $first,$second,$third,'Manual04-5440000000') { [void][IO.Directory]::CreateDirectory("$root\$part") }
    @('Generation=16','ProfileGpu=True','TraceTriggerFrame=500') | Set-Content "$root\active-profile.txt"
    @('PresentMonExit=0','ForcedStop=False') | Set-Content "$root\capture-status.txt"
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
      'Start,Manual01,10000000,10000000,180,2026-01-01T00:00:00Z',
      'End,Manual01,10000000,10000000,180,2026-01-01T00:00:00Z',
      'Start,Manual02,1820000000,10000000,180,2026-01-01T00:03:01Z',
      'Start,Manual03,3630000000,10000000,180,2026-01-01T00:06:02Z',
      'End,Manual03,3630000000,10000000,180,2026-01-01T00:06:02Z',
      'Start,Manual04,5440000000,10000000,180,2026-01-01T00:09:03Z',
      'Cancel,Manual04,5440000000,10000000,180,2026-01-01T00:09:03Z') | Set-Content "$root\markers.csv"
    $epoch = [datetimeoffset]::Parse('2026-01-01T00:00:00Z').ToUnixTimeMilliseconds()
    $raw = [Collections.Generic.List[string]]::new()
    $native = [Collections.Generic.List[string]]::new()
    $raw.Add('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsInPresentAPI,MsGPUBusy,MsGPUWait')
    $native.Add('utc_ms,window,native_present_ok_total,frame_us,present_call_us,submission_prepare_us,prep_lists_us_total,prep_copy_us_total,prep_upload_us_total,prep_objects_us_total,prep_card_us_total,prep_close_us_total,prep_settle_us_total,prep_submissions_total,prep_list_count_total,hybrid_bytes_total,mesh_pending_total,mip_send_us_total')
    # Ignore other executables, minor swap chains and the interval at the exclusive end.
    $raw.Add('other.exe,12,A,22000000,900,50,10,0')
    $raw.Add('vodka.exe,12,B,22000000,999,50,10,0')
    $raw.Add('vodka.exe,12,A,1810000000,800,50,10,0')
    $q = 10000000L
    for ($i=0; $i -le 2398; $i++) {
        # The first Present starts inside the window but its interval straddles the boundary.
        $ms = switch ($i) { 0 {'300'} 2 {'80'} 3 {'100'} 4 {'79.9999'} 5 {'99.9999'} default {'75'} }
        if ($i) { $q += [long](10000 * [double]$ms) }
        $raw.Add("vodka.exe,12,A,$q,$ms,50,70,NA")
        if ($i -le 5) {
            $utc = $epoch + [long](($q - 10000000) / 10000.0) + 50
            $us = [long](1000 * [double]$ms)
            $v = 100 * $i
            $native.Add("$utc,1,$i,$us,50000,483,$v,$v,$v,$v,$v,$v,$i,$i,$v,$i,0,$($i*6000)")
        }
        $q3 = 3630000000L + 750000L*$i
        if ($i -ge 1) { $q3 += 50000 }
        $ms3 = if ($i -eq 1) { '79.99999999' } else { '75' }
        $raw.Add("vodka.exe,12,A,$q3,$ms3,50,70,NA")
    }
    for ($i=0; $i -le 9; $i++) {
        $q2 = 1820000000L + 1000000L*$i
        $api = if ($i -eq 3) { 'NA' } else { '50' }
        $raw.Add("vodka.exe,12,A,$q2,100,$api,70,NA")
        $utc = $epoch + 181000 + 100*$i + 50
        if ($i -eq 6) { $utc += 10 }
        $window = if ($i -lt 2) { 2 } else { 3 }
        $v = 100 * ($i+1)
        $copy = if ($i -eq 1) { 1 } elseif ($i -eq 5) { '' } else { $v }
        $line = "$utc,$window,$i,100000,50000,300,$v,$copy,$v,$v,$v,$v,$i,$i,$v,$i,0,$($i*6000)"
        $native.Add($line)
        if ($i -eq 8) { $native.Add($line) }
    }
    [IO.File]::WriteAllLines("$root\continuous.csv",$raw)
    [IO.File]::WriteAllLines("$root\native.csv",$native)
    if ($Compare17) {
        @('Generation=17','ProfileGpu=True','TraceTriggerFrame=500') | Set-Content "$root\active-profile.txt"
        . "$PSScriptRoot\..\test17\Fast.ps1"
        $PatrickReport17 = New-PatrickReport17 -Output $root
        $timer = [Diagnostics.Stopwatch]::StartNew()
        & "$PSScriptRoot\PeakFrames.ps1" -Output $root -ReferenceFields
        $ms = $timer.ElapsedMilliseconds
        if ($PatrickReport17.FrameFields -ne 'PowerShell') { throw 'Expected reference reader' }
        $paths = @("$root\test16-peaks.csv","$root\test16-deadlines.csv","$root\$first\streaming-bursts.csv")
        foreach ($segment in $first,$second,$third) {
            foreach ($name in 'frame-bands','peak-frames','pacing') {
                $paths += "$root\$segment\$name.csv"
            }
        }
        $expected = @{}
        $original = @{}
        foreach ($file in $paths) {
            $expected[$file] = (Get-FileHash -LiteralPath $file).Hash
            $original[$file] = [IO.File]::ReadAllLines($file)
            Remove-Item -LiteralPath $file
        }
        $timer.Restart()
        & "$PSScriptRoot\PeakFrames.ps1" -Output $root
        $accelerated = $timer.ElapsedMilliseconds
        if ($PatrickReport17.FrameFields -ne 'Compiled') { throw 'Missing accelerated field reader' }
        Write-Host "Frame timing including compilation. PowerShell $ms ms. Compiled $accelerated ms."
        $changed = 0
        foreach ($file in $paths) {
            if ((Get-FileHash -LiteralPath $file).Hash -eq $expected[$file]) { continue }
            $changed++
            $old = $original[$file]
            $new = [IO.File]::ReadAllLines($file)
            Write-Host "Mismatch in $file ($($old.Length) vs $($new.Length) lines)"
            for ($i=0; $i -lt [math]::Min($old.Length,$new.Length); $i++) {
                if ($old[$i] -ceq $new[$i]) { continue }
                $firstDiff=0
                while ($firstDiff -lt [math]::Min($old[$i].Length,$new[$i].Length) -and
                    $old[$i][$firstDiff] -ceq $new[$i][$firstDiff]) { $firstDiff++ }
                $start=[math]::Max(0,$firstDiff-40)
                Write-Host "Row $i character $firstDiff"
                foreach ($text in $old[$i],$new[$i]) {
                    Write-Host $text.Substring($start,[math]::Min(150,$text.Length-$start))
                }
                break
            }
        }
        if ($changed) { throw "Compiled field reader changed $changed files" }
        Write-Host "Test 17 frame analysis identical across $($paths.Count) files. Reference $ms ms, compiled $accelerated ms."
    } else {
        & "$PSScriptRoot\PeakFrames.ps1" -Output $root
    }
    $results = @(Import-Csv "$root\test16-peaks.csv" | Sort-Object Segment)
    $bursts=@(Import-Csv "$root\$first\streaming-bursts.csv")
    if (!$bursts.Count -or @($bursts | Where-Object { $_.mip_send_us_delta -ne '6000' -or $_.NativeMatch -ne 'Aligned' }).Count -or
        (Test-Path "$root\$third\streaming-bursts.csv")) { throw 'Incorrect mip burst alignment' }
    $one,$two,$three = $results
    $lateBudget=@(Import-Csv "$root\test16-deadlines.csv" | Where-Object { $_.Segment -eq $first -and $_.TargetFPS -eq '60' })
    if ($lateBudget.Count -ne 1 -or $lateBudget[0].LongestMissStreak -ne '2398' -or $lateBudget[0].MeanAndP99WithinBudget) {
        throw 'Wrong slow streak or invalid diagnostic verdict'
    }
    . "$PSScriptRoot\Deadlines.ps1"
    $work=@{NativePresents=5; GeneratedPresents=0; NonzeroPresents=0; Checks='OK'; ProfileGpu='False'
        ObsOpenSamples=0; ObsKnownSamples=176; indirect_records_clipped=0; missing_mesh_pso=0}
    $budget=@{Intervals=@(16.666667,16.666667,16.666666,16.666668,16.6); Complete=$true
        NativePin=$true; Mode='Clean'; Segment='Manual'; Workload=$work; Gaps=0; DisplayComplete=$true}
    $budget.Sorted=[double[]]@($budget.Intervals | Sort-Object)
    $test=@(Get-PatrickDeadlines16 @budget)
    if ($test.Count -ne 5 -or $test[-1].Missed -ne 3 -or $test[-1].LongestMissStreak -ne 2 -or
        !$test[-1].CleanTimingEligible -or $test[-1].MeanAndP99WithinBudget -or !$test[0].MeanAndP99WithinBudget) {
        throw 'Deadline precision, ordering or budgeting error.'
    }
    $work.GeneratedPresents=1
    $rejected=@(Get-PatrickDeadlines16 @budget)
    if ($rejected[0].CleanTimingEligible -or $null -ne $rejected[0].MeanAndP99WithinBudget) { throw 'Generated frames accepted' }
    $work.GeneratedPresents=0
    $budget.Gaps=1
    $rejected=@(Get-PatrickDeadlines16 @budget)
    if ($rejected[0].CleanTimingEligible -or $null -ne $rejected[0].LongestMissStreak) { throw 'Missing pacing data accepted' }
    if ($one.TraceWindowIntervals -ne '17' -or $one.DisplayPeakMs -or $one.DisplayComplete -ne 'False') { throw 'Trace attribution or missing display handling failed.' }
    if ($results.Count -ne 3 -or $one.Complete -ne 'True' -or $one.Frames -ne '2398' -or $one.AtLeast80ms -ne '3' -or
        $one.AtLeast100ms -ne '1' -or $one.Below100ms -ne 'False' -or $one.NativeMatches -ne '3' -or
        $one.WithPrepDeltas -ne '3' -or [double]$one.P99ms -ne 75 -or [math]::Abs([double]$one.MeanMs - (75 + 59.9998/2398)) -gt 0.000001) {
        throw "Incorrect manual pacing or end-of-Present alignment. $one"
    }
    $band=Import-Csv "$root\$first\frame-bands.csv" | Where-Object Band -eq 'AtLeast100'
    if ($band.MipMeasured -ne '1' -or $band.MipBursts5ms -ne '1') { throw 'Bad burst coverage' }
    if ($band.hybrid_bytes_pct -ne '100' -or $band.mesh_pending_pct -ne '0' -or $band.hybrid_hold_failed_pct) {
        throw 'Sparse frame event denominators incorrect.'
    }
    $top = Import-Csv "$root\$first\peak-frames.csv" | Select-Object -First 1
    if ($top.MsBetweenPresents -ne '100' -or $top.MsGPUWait -or $top.prep_close_us_delta -ne '100' -or
        $top.prep_submissions_delta -ne '1' -or $top.submission_prepare_us -ne '483') { throw "Invalid peak attribution. $top" }
    $late = @(Import-Csv "$root\$second\peak-frames.csv" | Sort-Object { [long]$_.TimeInQPC })
    if ($two.Complete -ne 'False' -or $two.Below100ms -or $late.Count -ne 9 -or
        $late[0].prep_copy_us_delta -or $late[0].PrepComplete -ne 'False' -or $late[1].NativeWindow -or
        $late[2].MsInPresentAPI -or $late[2].NativeUtcMs -or $late[4].prep_copy_us_delta -or
        $late[5].NativeUtcMs -or $late[7].NativeUtcMs) { throw 'A partial, ambiguous, reset or missing sample was misattributed.' }
    if ($three.Below80ms -ne 'True' -or $three.SelectedFrames -ne '1' -or $three.NativeMatches -ne '0' -or
        $three.AtLeast80ms -ne '0') { throw 'Threshold rounded early or fallback peak missing.' }
    if (!$Compare17) { Write-Host 'Test 16 frame diagnosis passed.' }
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
