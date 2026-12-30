# Exercise the original readers and the streaming reader on the same data.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Fast.ps1"
$root = Join-Path $env:TEMP ('Patrick report ' + [guid]::NewGuid().ToString('N'))
$PatrickReport17 = $null
try {
    foreach ($generation in 16,17) {
        $output = Join-Path $root "T$generation"
        $dir = Join-Path $output 'Manual01-1'
        [void][IO.Directory]::CreateDirectory($dir)
        @("Generation=$generation",'ProfileGpu=True','Trial=PatrickUnified') | Set-Content "$output\active-profile.txt"
        'renders at 1920x1080 of a 1920x1080 output' | Set-Content "$output\larp-test.log"
        @('CaptureStartUTC=1970-01-01T00:00:00Z','CaptureEndUTC=1970-01-01T00:00:03Z') |
            Set-Content "$dir\capture-clock.txt"
        @('utc_ms,elapsed_us,surface_targets_total,pso_builds_total','0,0,1,2','2000,2000000,2,3') |
            Set-Content "$output\native.csv"
        @('elapsed_us,phase,total_ns,total_calls','0,submission,100,1') | Set-Content "$output\native.cpu.csv"
        @('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
            '0,2,"draws: omitted",99,1,99',
            '1000000,10,"mesh compute: [mesh, pixel]",4,1,2',
            '1000000,10,"mesh raster: [mesh, pixel]",2,2,1',
            '1000000,10,"mesh emulation compact",0.25,1,1',
            '1000000,10,"mesh emulation prepare",0.25,1,1',
            '1000000,10,"compute 39f0e9aeb156a61c direct 12x10x1",3.5,1.5,3',
            '1000000,10,"compute 39f0e9aeb156a61c direct 12x10x1",0.5,0.5,1',
            '1000000,10,"compute 39f0e9aeb156a61c direct 12x10x1 (compute queue)",1.5,1,2',
            '1000000,10,"compute 39f0e9aeb156a61c indirect max32",0.75,1,1',
            '1000000,10,"between lists",1,1,1',
            '1000000,10,"between lists: nested",50,1,1',
            '1000000,10,"layer: ambient lighting",0.5,1,1',
            '2000000,20,"draws: scene",20,1,20',
            '3000000,10,compute 22f4971293b8fdcc,0.5,1,1') | Set-Content "$output\native.phases.csv"
        if ($generation -eq 17) {
            $PatrickReport17 = New-PatrickReport17 -Output $output
            Write-PatrickStage17 $PatrickReport17 'Read counters'
            if ($PatrickReport17.Cpu.Count -ne 1 -or $PatrickReport17.Frames.Count -ne 2) { throw 'Counter cache' }
        }
        & "$PSScriptRoot\..\test3\Analyze.ps1" -Output $output
        & "$PSScriptRoot\..\test16\Survey.ps1" -Output $output
    }
    if ($PatrickReport17.PhaseReader -ne 'Streaming' -or $PatrickReport17.Windows.Count -ne 4) {
        throw 'Streaming reader did not run'
    }
    $window = $PatrickReport17.Windows[1]
    if ($null -ne $PatrickReport17.Windows[0].Start -or $window.Start -ne 0 -or
        $window.Main -ne 12.75 -or $window.Async -ne 1.5 -or $window.Samples.Count -ne 3 -or
        $window.Spans['39f0e9aeb156a61c'] -ne 3 -or $window.Longest['39f0e9aeb156a61c'] -ne 3) {
        throw 'Timing, queue overlap, shape or span aggregation changed'
    }
    foreach ($name in 'gpu-summary','gpu-windows','compute-shapes','compute-pipelines','mesh-pipelines') {
        $before = Import-Csv -LiteralPath "$root\T16\Manual01-1\$name.csv" | ConvertTo-Csv -NoTypeInformation
        $after = Import-Csv -LiteralPath "$root\T17\Manual01-1\$name.csv" | ConvertTo-Csv -NoTypeInformation
        $before = $before -join [Environment]::NewLine
        $after = $after -join [Environment]::NewLine
        if (!$before -or $before -cne $after) { throw "Changed $name in accelerated report" }
    }
    Write-PatrickStage17 $PatrickReport17 'GPU and workload'
    if (@(Import-Csv "$output\report-timing.csv").Count -ne 2) { throw 'Stage reporting failed' }

    # Two segments share immutable warnings and folded packet lines.
    $runtime = Join-Path $root 'Runtime'
    [void][IO.Directory]::CreateDirectory("$runtime\logs")
    'mock' | Set-Content "$runtime\test16-runtime-build.txt"
    @('Generation=17','Tuning=PatrickUnified') | Set-Content "$runtime\active-profile.txt"
    @('1970-01-01T00:00:01Z WARN fixture: outside the','host policy',
        '1970-01-01T00:00:02Z WARN hitch: frame interval exceeded dt_ms=1','21.5',
        '1970-01-01T00:00:03Z INFO unrelated') | Set-Content "$output\larp-test.log"
    Copy-Item -LiteralPath "$output\larp-test.log","$output\native.csv" -Destination "$runtime\logs"
    $pm = Join-Path $dir 'Patrick-Test16-PresentMon.csv'
    @('Application,ProcessID,SwapChainAddress,TimeInMs,MsBetweenPresents,MsGPUBusy',
        'vodka.exe,1,2,50,50,48','vodka.exe,1,2,100,50,48','vodka.exe,1,2,150,50,48') | Set-Content $pm
    foreach ($n in 1,2) {
        $dest = Join-Path $root "Analysis-$n"
        & "$PSScriptRoot\..\..\Collect-Patrick-Test16Results.ps1" -RuntimeRoot $runtime -PresentMonCsv $pm -SceneOutput $dest -ReportCache $PatrickReport17
        if ((Test-Path "$dest\native.csv") -or (Test-Path "$dest\larp-test.log") -or
            (Import-Csv "$dest\runtime-warning-summary.csv").HostPolicyRefusal -ne '1' -or
            (Import-Csv "$dest\hitches.csv").dt_ms -ne '121.5') { throw 'Segment log reuse failed' }
    }

    # ZIP includes nested, empty and binary entries. Verify contents after decompression.
    [IO.File]::WriteAllBytes("$output\AMD Profile fixture.rgp",[byte[]](0..255))
    [IO.File]::WriteAllText("$dir\empty.txt",'')
    $archive = Join-Path $root 'report.partial'
    Compress-PatrickReport17 -Output $output -Partial $archive
    $restore = Join-Path $root 'extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($archive,$restore)
    $prefix = (Get-Item -LiteralPath $output).FullName
    foreach ($file in (Get-ChildItem -LiteralPath $output -Recurse -File)) {
        $restored = Join-Path $restore $file.FullName.Substring($prefix.Length + 1)
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $restored).Hash) {
            throw "Archive did not preserve $($file.Name)"
        }
    }

    # An unfamiliar schema must discard accelerated results, never publish partial ones.
    'unexpected header' | Set-Content "$output\native.phases.csv"
    $retry = New-PatrickReport17 -Output $output
    Read-PatrickPhases17 -Cache $retry -Origin 0
    if ($retry.PhaseReader -ne 'PowerShell' -or $null -ne $retry.Windows) { throw 'Expected fallback' }
    Write-Host 'Test 17 report parity and ZIP round-trip passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
