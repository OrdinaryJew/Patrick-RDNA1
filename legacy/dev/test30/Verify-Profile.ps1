# Exercise the same wrapper as a real report with synthetic captures only.
$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('PatrickProfile30-'+[guid]::NewGuid().ToString('N'))
$session=Join-Path $root 'Capture'
$segment='Manual01-1090000'
$clock=1798216564770L
$utc=[DateTimeOffset]::FromUnixTimeMilliseconds($clock+90000).ToString('o')
$header='Event,Scene,StartQPC,Frequency,Seconds,StartUTC'
$start="Start,Manual01,1090000,1000,180,$utc"
$end="End,Manual01,1090000,1000,180,$utc"
[void][IO.Directory]::CreateDirectory($session)
try {
    $clock | Set-Content "$session\amd-trigger.txt"
    @($header,$start,$end) | Set-Content "$session\markers.csv"
    @('Application,TimeInQPC,MsBetweenPresents'
        foreach ($i in 0..2999) { "vodka.exe,$(1000000+100*$i),100" }
    ) | Set-Content "$session\continuous.csv" -Encoding Ascii
    @('UtcMs,Adapter,BusyPct'
        foreach ($i in 0..299) { "$($clock+$i*1000),0,98" }
    ) | Set-Content "$session\amd-adlx.csv" -Encoding Ascii
    $out=Join-Path $root 'Sensors'
    [void][IO.Directory]::CreateDirectory("$out\$segment")
    @('Generation=30','CaptureMode=Diagnostic','ProfileGpu=True','AmdWindowSeconds=300','Rgp=False','TraceTriggerFrame=0') | Set-Content "$out\active-profile.txt"
    @('Segment,Gaps,Complete',"$segment,0,True") | Set-Content "$out\test30-peaks.csv"
    @('Checks','OK') | Set-Content "$out\$segment\workload-summary.csv"
    @('PresentSpanSeconds=179.9','DataRows=1800','CaptureDurationValidated=True') | Set-Content "$out\$segment\capture-validation.txt"
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $row=Import-Csv "$out\test30-capture.csv"
    if ($row.BenchmarkEligible -ne 'True' -or $row.AmdComplete -ne 'True' -or
        $row.PresentTailMs -ne '100' -or $row.SensorTailMs -ne '1000' -or $row.TraceBytes -ne '0' -or $row.RgpRequested -ne 'False' -or
        (Import-Csv "$out\amd-profile-window.csv").RawTracePresent -ne 'False') {
        throw 'Sensor-only completion failed.'
    }
    @('Checks','Native sample gap above two seconds') | Set-Content "$out\$segment\workload-summary.csv"
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    if ((Import-Csv "$out\test30-capture.csv").BenchmarkEligible -ne 'False') { throw 'Timing gap was scored.' }
    @('Checks','OK') | Set-Content "$out\$segment\workload-summary.csv"
    # Test 21 completed its manual drive, then lost the last seconds of both streams.
    $original=Get-Content "$session\continuous.csv"
    $original[0..2921] | Set-Content "$session\continuous.csv" -Encoding Ascii
    $sensors=Get-Content "$session\amd-adlx.csv"
    $sensors[0..295] | Set-Content "$session\amd-adlx.csv" -Encoding Ascii
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $row=Import-Csv "$out\test30-capture.csv"
    if ($row.BenchmarkEligible -ne 'True' -or $row.AmdComplete -ne 'False' -or $row.ManualCovered -ne 'True' -or $row.ManualComplete -ne 'True' -or
        $row.PresentTailMs -ne '8000' -or $row.SensorTailMs -ne '6000' -or $row.Status -ne 'Complete' -or $row.AmdWindowStatus -ne 'Partial') {
        throw 'Truncated five-minute window changed the independently valid manual drive.'
    }
    $original | Set-Content "$session\continuous.csv" -Encoding Ascii
    [IO.File]::Delete("$session\amd-adlx.csv")
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $row=Import-Csv "$out\test30-capture.csv"
    if ($row.BenchmarkEligible -ne 'True' -or $row.AmdComplete -ne 'False' -or $row.AmdWindowStatus -ne 'No sensor samples' -or
        $row.PresentCoverage -ne 'True' -or (Test-Path "$out\amd-profile-sensors.csv")) {
        throw 'Missing ADLX changed the drive score or left stale samples.'
    }
    $sensors | Set-Content "$session\amd-adlx.csv" -Encoding Ascii
    $out=Join-Path $root 'Hung'
    [void][IO.Directory]::CreateDirectory("$out\$segment")
    @('Generation=30','CaptureMode=Diagnostic','ProfileGpu=True','AmdWindowSeconds=300','Rgp=False','TraceTriggerFrame=0') | Set-Content "$out\active-profile.txt"
    @('Segment,MeanFrameMs',"$segment,87.66") | Set-Content "$out\test30-summary.csv"
    @($header,$start) | Set-Content "$session\markers.csv"
    @('PresentSpanSeconds=111.422','DataRows=1272','CaptureDurationValidated=False') | Set-Content "$out\$segment\capture-validation.txt"
    [IO.File]::WriteAllBytes("$out\Patrick T30 - AMD Profile.rgp",[byte[]]::new(64))
    @(('x'*524288),'in the line at the removal: 12','flights, oldest first',
        'host GPU device removed while','waiting for the relay: GPU hung (0x887A0006);',
        'submission=39349 queue=graphics target_fence=40655 completed_at_check=unknown;',
        'no GPU diagnostics requested.') | Set-Content "$out\larp-sample.log" -Encoding Unicode
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $row=Import-Csv "$out\test30-capture.csv"
    if ($row.BenchmarkEligible -ne 'False' -or $row.ManualEnded -ne 'False' -or $row.Status -ne 'GPU hang' -or
        $row.AmdComplete -ne 'False' -or $row.Submission -ne '39349' -or $row.Fence -ne '40655' -or
        $row.PendingSubmissions -ne '12' -or $row.GpuError -ne '0x887A0006' -or $row.TraceBytes -ne '0' -or
        (Import-Csv "$out\amd-profile-window.csv").RawTracePresent -ne 'False') {
        throw 'Device removal or partial recording misclassified.'
    }
    $summary=Import-Csv "$out\test30-summary.csv"
    if ($summary.CaptureStatus -ne 'GPU hang' -or $summary.BenchmarkEligible -ne 'False' -or $summary.MeanFrameMs -ne '87.66') {
        throw 'Short segment in summary lost observations or scored as complete.'
    }
    $out=Join-Path $root 'Interrupted'
    [void][IO.Directory]::CreateDirectory($out)
    @('Generation=30','CaptureMode=Clean','Rgp=False') | Set-Content "$out\active-profile.txt"
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $row=Import-Csv "$out\test30-capture.csv"
    if ($row.Segment -ne $segment -or $row.Status -ne 'Partial manual' -or $row.BenchmarkEligible -ne 'False' -or
        $row.Rows -or (Test-Path "$out\amd-profile-window.csv")) { throw 'Missing receipt became a benchmark.' }
    Write-Host 'Test 30 verified valid, truncated and missing sensors, GPU failure, ignored traces and partial drives.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
