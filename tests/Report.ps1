# Export short offline fixtures. Sensor timestamps use Unix ms, frame clocks use separate QPC ticks.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Report.ps1"
$root = Join-Path ([IO.Path]::GetTempPath()) ('Patrick reports ' + [guid]::NewGuid().ToString('N'))
$cache = Join-Path $root 'Cache'
$desktop = Join-Path $root 'Desktop'
$run = Join-Path $root 'diagnostic-sample'
$clean = Join-Path $root 'clean-sample'
try {
    [void][IO.Directory]::CreateDirectory("$run\saves")
    [void][IO.Directory]::CreateDirectory($clean)
    [IO.File]::WriteAllText("$run\mode.txt",'Diagnostic')
    [IO.File]::WriteAllText("$run\profile.txt",'stock_x')
    [IO.File]::WriteAllText("$run\saves\play.log",'private')
    [IO.File]::WriteAllText("$run\private.csv",'private')
    [IO.File]::WriteAllText("$run\preset.txt",'test')
    @('QPC,Frequency,UTC,ProcessID','500,1000,1970-01-01T00:00:00.500Z,42') | Set-Content -LiteralPath "$run\opening-anchor.csv"
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
      'Start,Manual01,2000,1000,180,1970-01-01T00:00:02Z',
      'End,Manual01,2000,1000,180,1970-01-01T00:00:02Z') | Set-Content -LiteralPath "$run\markers.csv"
    @('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents'
      'PatrickRuntime.exe,42,0x1,1000,100'
      'PatrickRuntime.exe,42,0x1,2100,100'
      'PatrickRuntime.exe,42,0x1,2200,100') | Set-Content -LiteralPath "$run\continuous.csv"
    @('UtcMs,Adapter,BusyPct,CoreMHz,MemoryMHz,EdgeC,HotspotC,PowerW,FanRPM,VramMB',
      '1999,0,50,1500,1600,55,62,90,1100,7100',
      '2000,0,0,1500,1600,55,62,90,1100,7200',
      '2001,0,90,1500,1600,55,62,90,1100,',
      '2002,1,10,1000,1400,45,51,20,800,1100',
      '182000,0,88,1500,1600,55,62,90,1100,7999') | Set-Content -LiteralPath "$run\amd-adlx.csv"
    @('utc_ms,pid,working_set_bytes,private_bytes,obs_open,process_cpu_ms',
      '1999,42,1048576,2097152,0,151',
      '2000,42,2097152,3145728,1,152',
      '2001,42,4194304,5242880,0,153') | Set-Content -LiteralPath "$run\process-memory.csv"
    'Patrick FSR ok input=1920x1072 output=1920x1080' | Set-Content -LiteralPath "$run\play.log"
    @('[info] Patrick FSR ok input=1920x1072 output=1920x1080',
      'Patrick FSR ok input=1280x720 output=1920x1080',
      'Patrick FSR ok input=1280x720 output=') | Set-Content -LiteralPath "$run\play.err"
    [IO.File]::WriteAllText("$run\scale.txt",'Native')
    [IO.File]::WriteAllText("$run\last-preload.json",'{"Result":{"Status":"Observed","BlobsWritten":41}}')
    [IO.File]::WriteAllText("$run\cache-after.json",'{"Startup":{"ManifestState":"Loaded","MissingShaders":3}}')
    $first = Export-PatrickReport -Session $run -Cache $cache -Desktop $desktop
    if ($first -ne "$desktop\Patrick 1.0.3 T1 - Driving - Diagnostic - diagnostic-sample.zip") { throw 'Wrong archive path.' }
    [IO.File]::WriteAllText("$run\exit.txt",'0')
    $otherCache = Join-Path $root 'OtherProfile'
    $again = Export-PatrickReport -Session $run -Cache $otherCache -Desktop $desktop -ReadOnly
    if ($again -eq $first -or (Test-Path -LiteralPath $otherCache)) { throw 'Recovery touched another profile.' }
    $out = Join-Path $root 'Extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($first,$out)
    if ((Test-Path "$out\saves") -or (Test-Path "$out\private.csv") -or !(Test-Path "$out\preset.txt") -or
        !(Test-Path "$out\workload.json") -or !(Test-Path "$out\static-summary.json") -or
        !(Test-Path "$out\sharedcache-summary.json") -or
        !(Test-Path "$out\geometry-summary.json") -or !(Test-Path "$out\Opening-1000\scene-summary.csv")) { throw 'Diagnostic archive entries incorrect.' }
    $workload = Get-Content -LiteralPath "$out\workload.json" -Raw | ConvertFrom-Json
    if ([IO.File]::ReadAllText("$out\profile.txt") -cne 'stock_x' -or $workload.Profile -cne 'stock_x' -or
        $workload.Console -cne 'series-x' -or $workload.Render.ScaleMatchesSamples -or
        $workload.Render.Dimensions.Count -ne 2) { throw 'Wrong profile or mixed FSR samples accepted.' }
    if (![IO.File]::Exists("$out\last-preload.json") -or $workload.Cache.LastPreload -ne 'Observed' -or
        $workload.Cache.PreloadWrites -ne 41 -or $workload.Cache.MissingShaders -ne 3 -or
        $workload.Cache.ManifestState -ne 'Loaded') { throw 'Previous preload and actual drive evidence were conflated.' }
    $fsr = Get-Content -LiteralPath "$out\resolution.json" -Raw | ConvertFrom-Json
    if ($fsr.SuccessfulSamples -ne 3 -or $fsr.Dimensions.Count -ne 2 -or $fsr.Dimensions[1].Samples -ne 2) { throw 'FSR sample accounting failed.' }
    $rows = Import-Csv -LiteralPath "$out\resources.csv"
    $manual = @($rows | Where-Object { $_.Scene -eq 'Manual01-2000' })
    $vram = $manual | Where-Object { $_.Metric -eq 'VramMB' -and $_.AdapterOrPid -eq '0' }
    $busy = $manual | Where-Object { $_.Metric -eq 'BusyPct' -and $_.AdapterOrPid -eq '0' }
    $obs = $manual | Where-Object Metric -eq 'ObsOpenPct'
    $ram = $manual | Where-Object Metric -eq 'WorkingSetMiB'
    $all = $rows | Where-Object { $_.Scene -eq 'Overall' -and $_.Metric -eq 'VramMB' -and $_.AdapterOrPid -eq '0' }
    if ($vram.Samples -ne '1' -or $vram.Average -ne '7200' -or $all.Peak -ne '7999' -or
        $busy.Average -ne '45' -or $obs.Average -ne '50' -or $ram.Average -ne '3') { throw 'Sensor windows or units incorrect.' }

    [IO.File]::WriteAllText("$clean\mode.txt",'Clean')
    [IO.File]::WriteAllText("$clean\profile.txt",'unexpected content')
    [IO.File]::WriteAllText("$clean\capture-error.txt",'No ETW')
    foreach ($raw in 'geometry.csv','families.csv','topology.csv','static-summary.json','topology-summary.json','sharedcache-summary.json','sharedcache-candidates.csv') {
        [IO.File]::WriteAllText("$clean\$raw",'Ignored in Clean')
    }
    $second = Export-PatrickReport -Session $clean -Cache $cache -Desktop $desktop
    $third = Export-PatrickReport -Session $clean -Cache $cache -Desktop $desktop
    if ($second -eq $third -or !(Test-Path -LiteralPath $second) -or !(Test-Path -LiteralPath $third)) { throw 'Recovery overwrote a report.' }
    [IO.Compression.ZipFile]::ExtractToDirectory($third,"$root\Recovered")
    $recovered = Get-Content -LiteralPath "$root\Recovered\workload.json" -Raw | ConvertFrom-Json
    if ((Test-Path "$root\Recovered\profile.txt") -or $recovered.Profile -ne 'Unknown' -or $recovered.Console) {
        throw 'Unexpected profile data exported or attributed to a console.'
    }
    $missing = Get-Content -LiteralPath "$root\Recovered\resolution.json" -Raw | ConvertFrom-Json
    if ($missing.Status -ne 'Missing' -or $missing.MissingLogs.Count -ne 2 -or !(Test-Path "$root\Recovered\capture-error.txt") -or
        !(Test-Path "$root\Recovered\workload.json") -or (Test-Path "$root\Recovered\topology*") -or
        (Test-Path "$root\Recovered\families*") -or (Test-Path "$root\Recovered\static*") -or (Test-Path "$root\Recovered\sharedcache*") -or (Test-Path "$root\Recovered\geometry*")) { throw 'Clean recovery failed with missing logs.' }
    $reference = Join-Path $root 'external-sample'
    [void][IO.Directory]::CreateDirectory($reference)
    [IO.File]::WriteAllText("$reference\mode.txt",'External')
    foreach ($name in 'opening-anchor.csv','markers.csv','play.log','preset.txt','profile.txt','amd-adlx.csv','geometry-summary.json') {
        [IO.File]::Copy("$run\$name","$reference\$name")
    }
    @('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents'
      'PatrickRuntime.exe,42,0x1,2110,10'
      'larp.exe,41,0x1,2120,20'
      'larp.exe,42,0x1,2100,100'
      'larp.exe,42,0x1,2200,100') | Set-Content -LiteralPath "$reference\continuous.csv"
    @('PresentMonExit=0','ForcedStop=False','TargetExited=False','StopMethod=SessionClosed') |
        Set-Content -LiteralPath "$reference\capture-status.txt"
    $refZip = Export-PatrickReport -Session $reference -Cache $cache -Desktop $desktop
    [IO.Compression.ZipFile]::ExtractToDirectory($refZip,"$root\Comparison")
    $comparison = Import-Csv -LiteralPath "$root\Comparison\Manual01-2000\scene-summary.csv"
    $names = @(Get-ChildItem -LiteralPath "$root\Comparison" | ForEach-Object { $_.Name })
    if ($refZip -ne "$desktop\Patrick 1.0.3 T1 - External Larp-Navi - external-sample.zip" -or $comparison.Source -notlike 'External Larp-Navi*' -or
        $comparison.Settings -notlike '*unverified*' -or $comparison.Frames -ne '2' -or $comparison.Complete -ne 'False' -or
        $comparison.RecorderOK -ne 'False' -or [double]$comparison.AverageFPS -ne 10 -or
        @($names | Where-Object { $_ -notin 'mode.txt','markers.csv','Manual01-2000','capture-status.txt' }).Count) {
        throw 'External mode mixed processes, settings or non-timing data.'
    }
    @('PresentMonExit=0','ForcedStop=True','TargetExited=True','StopMethod=Killed') |
        Set-Content -LiteralPath "$reference\capture-status.txt"
    & "$PSScriptRoot\..\launcher\Mark-Patrick.ps1" -Session $reference -Split
    if ((Import-Csv "$reference\Manual01-2000\scene-summary.csv").RecorderOK -ne 'False') {
        throw 'Accepted a killed recorder.'
    }
    Write-Host 'Passed capture archive, sensor segmentation, FSR observations and interrupted recovery.'
} finally {
    if ([IO.Directory]::Exists($root)) { Remove-Item -LiteralPath $root -Recurse -Force }
}
