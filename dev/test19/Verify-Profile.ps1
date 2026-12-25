# Windows PowerShell 5.1, disposable input only. No driver, game or waiting.
$ErrorActionPreference='Stop'
if (!('Patrick.Test19.ProfileWindow' -as [type])) { Add-Type -Path "$PSScriptRoot\ProfileWindow.cs" }
$root=Join-Path $env:TEMP ('PatrickProfile19-'+[guid]::NewGuid().ToString('N'))
$session=Join-Path $root 'Capture'
$out=Join-Path $root 'Output'
[void][IO.Directory]::CreateDirectory($session)
[void][IO.Directory]::CreateDirectory($out)
try {
    'TraceTriggerFrame=1401' | Set-Content "$out\active-profile.txt" -Encoding ASCII
    $t=1798200000000L
    $native=Join-Path $out 'native.csv'
    $ascii=[Text.Encoding]::ASCII
    $rows=@(
        'utc_ms,mesh_indexed_draws_total,native_present_ok_total'
        "$($t-3000),0,1"
        "$($t-2500),2000,2"
        "$($t-100),2000,3"
        "$t,2500,4"
        "$($t+50),3000,5"
        "$($t+110),3600,6"
        "$($t+165),4500,7"
    )
    [IO.File]::WriteAllLines($native,[string[]]$rows,$ascii)
    $scan=[Patrick.Test19.ProfileWindow]::new($native)
    try {
        if ($scan.Poll($false)) { throw 'Single spike or four heavy frames triggered AMD sampling early.' }
        [IO.File]::AppendAllText($native,"$($t+210),5100,",$ascii)
        if ($scan.Poll($false)) { throw 'Partial CSV row accepted.' }
        [IO.File]::AppendAllText($native,"8" + [Environment]::NewLine,$ascii)
        if ($scan.Poll($false) -ne $t) { throw 'Missed first sustained geometry timestamp.' }
    } finally { $scan.Dispose() }

    if ([Patrick.Test19.ProfileWindow]::Start($t,($t+117000),180) -ne $t -or
        [Patrick.Test19.ProfileWindow]::Start(0,$t,180) -ne $t -or
        [Patrick.Test19.ProfileWindow]::Start($t,0,180) -ne $t -or
        [Patrick.Test19.ProfileWindow]::Start($t,($t+136000),180) -ne ($t+16000)) {
        throw 'Incorrect five-minute selection.'
    }
    $q=1000000L
    $utc=[DateTimeOffset]::FromUnixTimeMilliseconds($t+136000).ToString('o')
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
        "Start,Manual01,1000123,1000,180,$utc","Cancel,Manual01,1000123,1000,180,$utc",
        "Start,Manual02,1136000,1000,180,$utc","End,Manual02,1136000,1000,180,$utc") |
        Set-Content -LiteralPath "$session\markers.csv" -Encoding Ascii
    $pm=[Collections.Generic.List[string]]::new()
    $pm.Add('Application,TimeInQPC,MsBetweenPresents')
    $pm.Add('other.exe,1140000,10')
    for ($i=0;$i -le 3160;$i++) { $pm.Add("vodka.exe,$($q+$i*100),100") }
    [IO.File]::WriteAllLines("$session\continuous.csv",$pm.ToArray(),$ascii)
    $sensors=[Collections.Generic.List[string]]::new()
    $sensors.Add('UtcMs,Adapter,BusyPct')
    for ($i=0;$i -le 316;$i++) {
        $sensors.Add("$($t+$i*1000),0,98")
        if ($i -lt 190) { $sensors.Add("$($t+$i*1000),1,10") }
    }
    [IO.File]::WriteAllLines("$session\amd-adlx.csv",$sensors.ToArray(),$ascii)
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out
    $summary=@(Import-Csv -LiteralPath "$out\amd-profile-window.csv")
    $full=$summary | Where-Object Adapter -eq '0'
    $short=$summary | Where-Object Adapter -eq '1'
    if ($summary.Count -ne 2 -or $full.Trigger -ne 'ShiftedForManual' -or
        $full.StartUtcMs -ne [string]($t+16000) -or $full.Manual -ne 'Manual02' -or
        $full.Complete -ne 'True' -or $full.ManualCovered -ne 'True' -or $full.Samples -ne '300' -or
        $full.EstimatedOrdinalSecondsFromManual -ne '4' -or $full.RawTracePresent -ne 'False' -or
        $full.Presents -ne '2999' -or $short.ManualCovered -ne 'False' -or $short.Complete -ne 'False') {
        throw 'Bad telemetry coverage or marker alignment.'
    }
    $out2=Join-Path $root 'EarlyExit'
    [void][IO.Directory]::CreateDirectory($out2)
    [IO.File]::WriteAllText("$session\amd-trigger.txt",[string]$t,$ascii)
    $sensors.RemoveRange(50,$sensors.Count-50)
    [IO.File]::WriteAllLines("$session\amd-adlx.csv",$sensors.ToArray(),$ascii)
    & "$PSScriptRoot\Profile.ps1" -Session $session -Output $out2
    $partial=@(Import-Csv -LiteralPath "$out2\amd-profile-window.csv")
    if ($partial.Complete -contains 'True' -or $partial.ManualCovered -contains 'True' -or
        !(Test-Path -LiteralPath "$out2\status.txt")) { throw 'Early exit reported as complete.' }
    Write-Host 'Test 19 AMD geometry trigger, five-minute coverage, cancellation, alignment and early exit verified.'
} finally { Remove-Item -LiteralPath $root -Force -Recurse }
