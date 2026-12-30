# Keep interrupted captures separate from the scored reports. Never rerun -Split on a live session.
[CmdletBinding()]
param([ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=17,[string]$Desktop = [Environment]::GetFolderPath('Desktop'))
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-PatrickRecoveryStatus($Files) {
    "INCOMPLETE | Recovered Test $Generation diagnostics only. No benchmark score."
    'Raw rows may be truncated. Spans include gaps and do not prove continuous coverage.'
    $exitInfo = if ($Files['capture-status.txt']) { Get-Content -LiteralPath $Files['capture-status.txt'] }
    if ($exitInfo -notcontains 'PresentMonExit=0' -or $exitInfo -notcontains 'ForcedStop=False') {
        'Clean PresentMon exit unconfirmed.'
    }
    if (!$Files['native.csv']) { 'Missing native frame probes.' }
    if (!$Files['continuous.csv']) { 'Missing PresentMon CSV.'; return }
    try {
        $chain = Import-Csv -LiteralPath $Files['continuous.csv'] |
            Where-Object { $_.Application -eq 'vodka.exe' -and $_.TimeInQPC -match '^\d{1,18}$' } |
            Group-Object -Property ProcessID,SwapChainAddress | Sort-Object Count -Descending | Select-Object -First 1
        if (!$chain) { 'No usable game timestamps.'; return }
        $ticks = @($chain.Group | ForEach-Object { [long]$_.TimeInQPC } | Sort-Object)
        "Most frequent game swap chain has $($ticks.Count) timestamped rows."
        if ($Files['opening-anchor.csv']) {
            $anchor = Import-Csv -LiteralPath $Files['opening-anchor.csv'] | Select-Object -First 1
            if ($anchor.Frequency -match '^[1-9]\d{0,11}$') {
                $span = [math]::Round(($ticks[-1] - $ticks[0]) / [double]$anchor.Frequency, 2)
                "Observed session span $span s. Opening target 480 s."
            } else { 'Invalid opening clock.' }
        } else { 'Missing opening clock.' }
        if (!$Files['markers.csv']) { 'Missing manual markers.'; return }
        $marks = @(Import-Csv -LiteralPath $Files['markers.csv'])
        foreach ($m in $marks) {
            if ($m.Event -ne 'Start' -or $m.Scene -notmatch '^Manual\d+$') { continue }
            $events = @($marks | Where-Object { $_.Scene -eq $m.Scene -and $_.StartQPC -eq $m.StartQPC })
            if ($events.Event -contains 'Cancel') { "$($m.Scene) cancelled."; continue }
            $state = if ($events.Event -contains 'End') { 'end recorded' } else { 'start only' }
            if ($m.Frequency -notmatch '^[1-9]\d{0,11}$' -or $m.StartQPC -notmatch '^\d{1,18}$' -or $m.Seconds -ne '180') {
                "$($m.Scene) $state. Invalid timing metadata."
                continue
            }
            $start = [long]$m.StartQPC
            $stop = $start + [long]$m.Frequency * 180
            $window = @($ticks | Where-Object { $_ -ge $start -and $_ -lt $stop })
            if ($window.Count -lt 2) { "$($m.Scene) $state. Insufficient timestamps."; continue }
            $span = [math]::Round(($window[-1] - $window[0]) / [double]$m.Frequency, 2)
            "$($m.Scene) $state. Observed span $span s of 180 s requested."
        }
    } catch { 'Incomplete timing metadata. Review the raw files.' }
}

$runs = Join-Path $env:LOCALAPPDATA "Patrick\Prerelease-1.0.2\Test$Generation\Runs"
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
$taken = $false
try {
    try { $taken=$lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken=$true }
    if (!$taken) { throw 'Another Patrick operation is active.' }
    if (Get-Process -Name vodka,PresentMon-2.6.0-x64,PatrickAmd,RadeonDeveloperPanelCLI -ErrorAction SilentlyContinue) {
        throw 'Exit the game and wait for recording and profiling to finish before recovery.'
    }
    Assert-PlainPath $runs
    Assert-PlainPath $Desktop
    if (!(Test-Path -LiteralPath $Desktop -PathType Container)) { throw 'Desktop folder unavailable.' }
    if (!(Test-Path -LiteralPath $runs -PathType Container)) { Write-Warning "No Test $Generation runs found."; return }
    $candidates = Get-ChildItem -LiteralPath $runs -Directory |
        Where-Object { $_.Name -match '^\d{8}-\d{6}-\d{3}-[a-f0-9]{6}$' } | Sort-Object Name -Descending
    foreach ($run in $candidates) {
        $stamp = $run.Name
        $session = Join-Path $run.FullName 'Capture'
        $runtime = Join-Path $run.FullName 'Runtime'
        $logs = Join-Path $runtime 'logs'
        $profileFile = Join-Path $runtime 'active-profile.txt'
        $done = Join-Path $session 'recovery-saved.txt'
        Assert-PlainPath $session
        if (!(Test-Path -LiteralPath $session -PathType Container) -or (Test-Path -LiteralPath $done)) { continue }
        if (Test-Path -LiteralPath (Join-Path $session 'report-complete.txt')) { continue }
        if (Get-ChildItem -LiteralPath $Desktop -File -Filter "Patrick 1.0.2 T$Generation - * - $stamp.zip") { continue }
        Assert-PlainPath $profileFile
        if (!(Test-Path -LiteralPath $profileFile -PathType Leaf)) { continue }
        $flags = @(Get-Content -LiteralPath $profileFile)
        if ($flags -notcontains "Generation=$Generation" -or $flags -notcontains 'Trial=PatrickUnified') { continue }
        $mode = if ($flags -contains 'Rgp=True' -or $flags -contains 'CaptureMode=AMD Profile') { 'AMD Profile' } elseif ($flags -contains 'ProfileGpu=True') { 'Diagnostic' } else { 'Clean' }

        # Only known telemetry. Never copy UserData, shader caches or unrelated files.
        $files = @{}
        $sources = @{
            $session = 'continuous.csv','markers.csv','events.csv','opening-anchor.csv','capture-status.txt','presentmon-stderr.txt',
                'process-memory.csv','hardware.csv','hardware-status.txt','amd-adlx.csv','amd-status.txt'
            $runtime = 'active-profile.txt','BUILD-ID.txt','test16-runtime-build.txt','patrick-preload.txt','patrick-assets16.csv'
            $logs = 'native.csv','native.cpu.csv','native.phases.csv','native.assets.csv','native.bindings.csv','shader-misses.csv','patrick-previous.txt'
        }
        if ($Generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
            $sources[$logs] += 'patrick-catalog24.csv','patrick-catalog24.txt','patrick-bake24.csv','patrick-discoveries24.csv','patrick-static24.txt',
                'patrick-objects23.txt','patrick-sources24.txt','patrick-compute24.txt','patrick-pairs23.txt','patrick-tiles23.txt'
        }
        if ($Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { $sources[$logs] += 'patrick-render25.txt','patrick-inputs25.txt' }
        if ($Generation -in 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { $sources[$logs] += 'patrick-probe26.txt','patrick-geometry26.txt' }
        if ($Generation -ge 29) { $sources[$logs] += 'patrick-assets29.txt' }
        if ($Generation -ge 28) { $sources[$logs] += 'patrick-vertex28.txt' }
        if ($Generation -in 61,62) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt','patrick-depth60.txt','patrick-scene61.txt' }
        if ($Generation -eq 60) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt','patrick-depth60.txt' }
        if ($Generation -eq 59) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt' }
        if ($Generation -eq 58) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt' }
        if ($Generation -eq 57) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt' }
        if ($Generation -eq 56) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt' }
        if ($Generation -eq 55) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt' }
        if ($Generation -eq 54) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt' }
        if ($Generation -eq 53) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt' }
        if ($Generation -eq 52) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt' }
        if ($Generation -eq 51) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt' }
        if ($Generation -eq 50) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt' }
        if ($Generation -eq 49) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt' }
        if ($Generation -eq 48) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt' }
        if ($Generation -eq 47) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt' }
        if ($Generation -eq 46) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt' }
        if ($Generation -eq 45) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt' }
        if ($Generation -eq 44) { $sources[$logs] += 'patrick-device43.txt','patrick-direct44.txt','patrick-transform44.txt' }
        if ($Generation -eq 43) { $sources[$logs] += 'patrick-device43.txt' }
        if ($Generation -ge 42) { $sources[$logs] += @('patrick-pages42.txt','patrick-lineage42.txt','patrick-visibility42.txt') }
        if ($Generation -ge 41) { $sources[$logs] += @('patrick-rotation41.txt','patrick-static41.txt','patrick-witness41.txt','patrick-source41.txt') }
        if ($Generation -ge 40) { $sources[$logs] += @('patrick-residency40.txt','patrick-lanes40.txt','patrick-hot-hits40.txt','patrick-compact40.txt') }
        if ($Generation -ge 39) { $sources[$logs] += @('patrick-mips39.txt','patrick-descriptors39.txt','patrick-descriptor-sites39.txt') }
        if ($Generation -ge 38) { $sources[$logs] += @('patrick-closure38.txt','patrick-queues38.txt','patrick-census38.txt','patrick-bindings38.txt','patrick-edges38.txt','patrick-geometry38.txt','patrick-gates38.txt','patrick-route34.txt') }
        if ($Generation -ge 37) { $sources[$logs] += @('patrick-source37.txt','patrick-words37.txt','patrick-kernel37.txt','patrick-bank37.txt','patrick-replay37.txt') }
        if ($Generation -ge 36) { $sources[$logs] += @('patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt') }
        if ($Generation -ge 34) { $sources[$logs] += @('patrick-route34.txt','patrick-raster34.txt') }
        if ($Generation -ge 32) { $sources[$logs] += @('patrick-gpu32.txt','patrick-compute32.txt') }
        if ($Generation -ge 31) { $sources[$logs] += 'patrick-gpu31.txt' }
        if ($Generation -ge 27) { $sources[$logs] += 'patrick-indirect27.txt','patrick-input27.txt','patrick-compute27.txt' }
        if ($Generation -eq 23) {
            $sources[$logs] += 'patrick-catalog23.csv','patrick-catalog23.txt','patrick-objects23.txt',
                'patrick-compute23.txt','patrick-pairs23.txt','patrick-tiles23.txt','patrick-local23.txt','patrick-learned23.txt'
        }
        if ($mode -eq 'AMD Profile') { $sources[$session] += 'Patrick.rgp' }
        Assert-PlainPath $logs
        if (Test-Path -LiteralPath $logs -PathType Container) {
            $sources[$logs] += @(Get-ChildItem -LiteralPath $logs -File | Where-Object {
                $_.Name -match '^(larp-\d{8}-\d{6}\.log|patrick-test(?:1[789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)-profile-\d{8}-\d{6}-\d{3}\.txt)$'
            } | Select-Object -ExpandProperty Name)
        }
        foreach ($folder in $sources.Keys) {
            foreach ($name in $sources[$folder]) {
                $path = Join-Path $folder $name
                if (!(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
                Assert-PlainPath $path
                if ((Get-Item -LiteralPath $path).Length) { $files[$name] = $path }
            }
        }
        if (!$files['continuous.csv'] -and !$files['native.csv'] -and !$files['Patrick.rgp'] -and !$files['native.phases.csv']) { continue }
        $status = @(Get-PatrickRecoveryStatus $files)
        if ($mode -eq 'AMD Profile') {
            if ($files['Patrick.rgp']) { $status += 'AMD trace completeness is unverified. Review before sharing.' }
            else { $status += 'AMD trace missing or empty.' }
        }
        $zip = Join-Path $Desktop "Patrick 1.0.2 T$Generation - RECOVERED INCOMPLETE - $mode - $stamp.zip"
        $temp = Join-Path $Desktop ("Patrick-T$Generation-" + [guid]::NewGuid().ToString('N') + '.partial')
        $archive = [IO.Compression.ZipFile]::Open($temp, [IO.Compression.ZipArchiveMode]::Create)
        try {
            try {
                foreach ($name in $files.Keys) {
                    $target = if ($name -eq 'Patrick.rgp') { "Patrick T$Generation - AMD Profile.rgp" } else { $name }
                    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$files[$name],$target,[IO.Compression.CompressionLevel]::Fastest)
                }
                $writer = [IO.StreamWriter]::new($archive.CreateEntry('status.txt').Open())
                try { foreach ($line in $status) { $writer.WriteLine($line) } } finally { $writer.Dispose() }
            } finally { $archive.Dispose() }
            $check = [IO.Compression.ZipFile]::OpenRead($temp)
            try { if ($check.Entries.Count -ne ($files.Count + 1)) { throw 'Recovery archive incomplete.' } }
            finally { $check.Dispose() }
            [IO.File]::Move($temp,$zip)
        } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
        try { [IO.File]::Open($done,[IO.FileMode]::CreateNew).Dispose() }
        catch { Write-Warning 'ZIP saved but the local recovery marker could not be recorded.' }
        $status | Write-Host
        Write-Host "Recovered raw diagnostics at $zip"
        return
    }
    Write-Warning "No unreported Test $Generation captures with saved telemetry."
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
