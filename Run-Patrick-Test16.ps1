# Launch Patrick Test 16 with GeometryFine rendering and selectable memory policies.
[CmdletBinding()]
param(
    [switch]$StartupCheck,
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$GameExe = '',
    [ValidateSet('series-s','series-x')][string]$Console = 'series-s',
    [ValidateRange(0,1048576)][int]$StreamBudget = 0,
    [ValidateRange(0,1048576)][int]$CardBudget = 0,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Indexed',
    [ValidateSet('Release','Reference','Reserve','Spill','Control','Performance','Trace')][string]$Tuning = 'Release',
    [ValidateSet('Baseline','Scale','Mesh','Light','Shadow','Focus','Depth','Control','Reference','Throughput','Room','Atlas','Trace','FullHD','Anchor','Batch','Steady','Cascade','Inspect','Surface','Replay','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified')]
    [string]$Trial,
    [string]$TestCache,
    [switch]$ProfileGpu,
    [switch]$CoarseGpu,
    [switch]$TraceBindings,
    [switch]$GpuTiming,
    [switch]$PrepareShaders,
    [switch]$Repair17,
    [switch]$Replay28,
    [switch]$Replay29,
    [string]$ReleaseUserDataRoot,
    [ValidateSet('borderless','windowed')][string]$DisplayMode
)
$ErrorActionPreference = 'Stop'
$nine = $Trial -in 'PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified'
$eight = $Trial -in 'PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified'
Set-StrictMode -Version Latest
if (($Replay28 -or $Replay29) -and (!$PrepareShaders -or !$Repair17 -or $Trial -ne 'PatrickUnified')) {
    throw 'Shader replay requires PatrickUnified preparation in repair mode.'
}

$exe = Join-Path $RuntimeRoot 'vodka.exe'
$launcher = Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'
$marker = Join-Path $RuntimeRoot '.patrick-test16-v080-candidate'
$buildManifest = Join-Path $RuntimeRoot 'test16-runtime-build.txt'
$buildIdFile = Join-Path $RuntimeRoot 'BUILD-ID.txt'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Runtime missing: $exe" }
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw "Launcher missing: $launcher" }
if (-not (Test-Path -LiteralPath $buildManifest -PathType Leaf)) { throw "Patrick build manifest missing at $buildManifest" }
if (-not (Test-Path -LiteralPath $buildIdFile -PathType Leaf)) { throw "Patrick BUILD-ID missing at $buildIdFile" }
if (-not (Test-Path -LiteralPath $marker -PathType Leaf) -or (Get-Content -LiteralPath $marker -Raw).Trim() -ne 'supported') {
    throw 'Patrick runtime marker missing. Run shader preparation again.'
}
$manifestText = Get-Content -LiteralPath $buildManifest -Raw
$expectedHashLine = [regex]::Match($manifestText, '(?m)^ExeSHA256=([A-Fa-f0-9]{64})\s*$')
if (-not $expectedHashLine.Success) { throw 'Build manifest does not contain a valid ExeSHA256. Prepare the runtime again before launching.' }
$expectedHash = $expectedHashLine.Groups[1].Value.ToUpperInvariant()
$actualHash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToUpperInvariant()
if ($actualHash -ne $expectedHash) { throw "Installed runtime hash mismatch. Expected $expectedHash; found $actualHash. Refusing to launch." }
$manifestBuildId = [regex]::Match($manifestText, '(?m)^BuildId=(.+)\s*$')
if (-not $manifestBuildId.Success -or $manifestBuildId.Groups[1].Value.Trim() -ne (Get-Content -LiteralPath $buildIdFile -Raw).Trim()) { throw 'BUILD-ID.txt does not match the build manifest. Refusing to launch.' }

$settingsRoot = if ($ReleaseUserDataRoot) { Join-Path $ReleaseUserDataRoot 'data' } else { Join-Path $RuntimeRoot 'data' }
$cacheRoot = if ($ReleaseUserDataRoot) { Join-Path $ReleaseUserDataRoot 'cache-1.0.1-5806dd79' } else { Join-Path $RuntimeRoot 'cache' }
if ($Trial) {
    if (!$TestCache -or !$ReleaseUserDataRoot -or $Tuning -ne 'Release') { throw 'Trial requires isolated data, cache and Release tuning.' }
    $cacheRoot = $TestCache
}
if ($ReleaseUserDataRoot) { New-Item -ItemType Directory -Force $settingsRoot,$cacheRoot | Out-Null }
$settings = Get-ChildItem -LiteralPath $settingsRoot -Filter 'settings.ini' -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $settings -and !$ReleaseUserDataRoot) { throw 'settings.ini not found; no settings were changed.' }
$backup = Join-Path $RuntimeRoot 'test16-settings-before.ini'
if ($settings -and (Test-Path -LiteralPath $backup)) {
    Copy-Item -LiteralPath $settings.FullName -Destination (Join-Path $RuntimeRoot ("interrupted-" + [guid]::NewGuid().ToString('N') + ".ini"))
    Copy-Item -LiteralPath $backup -Destination $settings.FullName -Force
    Remove-Item -LiteralPath $backup
}
if (!$ReleaseUserDataRoot) {
$textureLines = @(Get-Content $settings.FullName | Where-Object { $_ -match '^\s*texture_detail\s*=' })
if ($textureLines.Count -ne 1 -or $textureLines[0] -notmatch '^\s*texture_detail\s*=\s*1 level down\s*$') {
    throw 'The Patrick runtime requires exactly one texture_detail = 1 level down setting. No settings were changed.'
}
}

# Diagnostic toggles carried forward from the Test 6/7 profile and supported by the pinned runtime.
# Test 16 uses the staged copy only. Fit and Trace share all quality settings.
$control = $Tuning -eq 'Control'
$performance = $Tuning -eq 'Performance'
$headroom = $Tuning -in @('Release','Reference','Reserve','Trace')
$spill = $Tuning -in @('Release','Reference','Spill','Trace')
$fit = !$control
$lowTargets = $false
$values = @{
    LARP_DATA_DIR=$settingsRoot
    LARP_CACHE_DIR=$cacheRoot
    LARP_HOME=$RuntimeRoot
    LARP_GAME_DIR=$null
    LARP_SHADER_REPLACE=(Join-Path $RuntimeRoot 'shader-replace')
    LARP_FSR_PATH=$null
    LARP_FRAME_GENERATION='off'
    LARP_UPSCALER='fsr'
    LARP_SKIP_SHADOW_MESH='0'
    PATRICK_RESERVE='1'
    PATRICK_TIGHT='0'
    PATRICK_SHARED=[string][int]($spill -or $performance)
    PATRICK_HEADROOM16=[string][int]$headroom
    PATRICK_FINAL16=[string][int]($Tuning -in @('Release','Trace'))
    PATRICK_RING12='0'
    PATRICK_SOFT_POOL=[string][int]$headroom
    PATRICK_SPILL_MB=$(if ($spill) {'768'} elseif ($performance) {'384'} else {'128'})
    LARP_RESOLUTION=$(if ($performance) {'1280x720'} else {'1664x936'})
    LARP_DRAW_SCALE=$(if ($performance) {'0.60'} else {$null})
    LARP_TEXTURE_DETAIL=$(if ($performance) {'2'} else {'1'})
    LARP_UPSCALER_SCALE=$(if ($performance) {'0.6666667'} else {$null})
    LARP_MESH_PRUNE_OUTPUTS=$(if ($fit) {'2'} else {'0'})
    LARP_AMBIENT=$null
    LARP_AMBIENT_SPECULAR=$null
    LARP_AMBIENT_PROBE_GRID=$(if ($performance) {'64'} else {$null})
    LARP_AMBIENT_AO_TAPS=$(if ($performance) {'8'} else {$null})
    LARP_AMBIENT_FAST_RESOLVE=$(if ($performance) {'1'} else {$null})
    LARP_AMBIENT_COHERENT_GATHER=$(if ($performance) {'1'} else {$null})
    PATRICK_WAKE='1'
    PATRICK_EFFICIENT='1'
    PATRICK_LOCAL_PACK='1'
    LARP_TEXTURE_ASYNC_UPLOAD='1'
    PATRICK_RESIDENCY='1'
    PATRICK_SMALL_RING='0'
    LARP_ALIAS_SHARE='1'
    LARP_HOST_RAM_FLOOR_MB='768'
    LARP_NOTE_BUFFERS='1'
    LARP_CARD_TIMES=$(if ($Tuning -eq 'Trace') {'1'} else {'0'})
    LARP_HITCH_MS='100'
    LARP_HAIR_TILE_SHADOWS='on'
    LARP_PS_KEEP_WATERFALL='1'
    LARP_STREAM_PRESSURE_MARGIN_PCT='13'
    LARP_MESH_EMU_INDEXED=$(if ($MeshMode -eq 'Indexed') {'1'} else {'0'})
    LARP_MESH_EMU_COMPACT=$(if ($MeshMode -eq 'Indexed') {'1'} else {'0'})
    LARP_MESH_EMU_BATCH='1'
    LARP_MESH_ROOT_DELTA='1'
    LARP_MESH_SCOPED_BARRIERS='1'
    LARP_PLACED_UNMAP_EVICT='1'
    LARP_COPY_SLAB_REUSE='1'
    LARP_TEX_BLOCK_MB='8'
    LARP_COPY_SLAB='1'
    PATRICK_ADAPTIVE='1'
    PATRICK_COPY_REUSE='1'
    PATRICK_BOUNDED='1'
    LARP_POOL_PACK='1'
    LARP_UHD_PACK='1'
    PATRICK_ADAPTIVE_V2='1'
    PATRICK_PROBES='1'
    LARP_GEOMETRY_CHUNK_MB='1'
    LARP_GEOMETRY_FULLEST_FIRST='0'
    LARP_MESH_FAST='0'
    LARP_STREAM_TOTAL_CAP='0'
    # The RX 5500 XT reports 8151 MiB, below Legacy's 8192 MiB threshold.
    LARP_SHADOW_SLABS='1'
    LARP_COPY_SLAB_BUDGET='1'
}
if ($Trial) {
    # Identical Release settings except for one selected experiment.
    $runtimeVersion = if ($Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt")) {
        Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt"
    }
    $test62 = $runtimeVersion -eq 'patrick-1.0.2-test62'
    $test61 = $test62 -or $runtimeVersion -eq 'patrick-1.0.2-test61'
    $test60 = $test61 -or $runtimeVersion -eq 'patrick-1.0.2-test60'
    $test59 = $test60 -or $runtimeVersion -eq 'patrick-1.0.2-test59'
    $test58 = $test59 -or $runtimeVersion -eq 'patrick-1.0.2-test58'
    $test57 = $test58 -or $runtimeVersion -eq 'patrick-1.0.2-test57'
    $test56 = $test57 -or $runtimeVersion -eq 'patrick-1.0.2-test56'
    $test55 = $test56 -or $runtimeVersion -eq 'patrick-1.0.2-test55'
    $test54 = $test55 -or $runtimeVersion -eq 'patrick-1.0.2-test54'
    $test53 = $test54 -or $runtimeVersion -eq 'patrick-1.0.2-test53'
    $test52 = $test53 -or $runtimeVersion -eq 'patrick-1.0.2-test52'
    $test51 = $test52 -or $runtimeVersion -eq 'patrick-1.0.2-test51'
    $test50 = $test51 -or $runtimeVersion -eq 'patrick-1.0.2-test50'
    $test49 = $test50 -or $runtimeVersion -eq 'patrick-1.0.2-test49'
    $test48 = $test49 -or $runtimeVersion -eq 'patrick-1.0.2-test48'
    $test47 = $test48 -or $runtimeVersion -eq 'patrick-1.0.2-test47'
    $test46 = $test47 -or $runtimeVersion -eq 'patrick-1.0.2-test46'
    $test45 = $test46 -or $runtimeVersion -eq 'patrick-1.0.2-test45'
    $test44 = $test45 -or $runtimeVersion -eq 'patrick-1.0.2-test44'
    $test43 = $test44 -or $runtimeVersion -eq 'patrick-1.0.2-test43'
    $test42 = $test43 -or $runtimeVersion -eq 'patrick-1.0.2-test42'
    $test41 = $test42 -or $runtimeVersion -eq 'patrick-1.0.2-test41'
    $test40 = $test41 -or $runtimeVersion -eq 'patrick-1.0.2-test40'
    $test39 = $test40 -or $runtimeVersion -eq 'patrick-1.0.2-test39'
    $test38 = $test39 -or $runtimeVersion -eq 'patrick-1.0.2-test38'
    $test37 = $test38 -or $runtimeVersion -eq 'patrick-1.0.2-test37'
    $test36 = $test37 -or $runtimeVersion -eq 'patrick-1.0.2-test36'
    $test35 = $test36 -or $runtimeVersion -eq 'patrick-1.0.2-test35'
    $test34 = $test35 -or $runtimeVersion -eq 'patrick-1.0.2-test34'
    $test33 = $test34 -or $runtimeVersion -eq 'patrick-1.0.2-test33'
    $test32 = $test33 -or $runtimeVersion -eq 'patrick-1.0.2-test32'
    $test31 = $test32 -or $runtimeVersion -eq 'patrick-1.0.2-test31'
    $test30 = $test31 -or $runtimeVersion -eq 'patrick-1.0.2-test30'
    $test29 = $test30 -or $runtimeVersion -eq 'patrick-1.0.2-test29'
    $test28 = $test29 -or $runtimeVersion -eq 'patrick-1.0.2-test28'
    if ($Replay29 -and (!$test29 -or $Replay28)) { throw 'Delta preparation requires a compatible shader delta runtime.' }
    if ($Replay28 -and (!$test28 -or $test29)) { throw 'Replay preparation requires the Test 28 runtime.' }
    $test27 = $test28 -or $runtimeVersion -eq 'patrick-1.0.2-test27'
    $test26 = $test27 -or $runtimeVersion -eq 'patrick-1.0.2-test26'
    $test25 = $test26 -or $runtimeVersion -eq 'patrick-1.0.2-test25'
    $test24 = $test25 -or $runtimeVersion -eq 'patrick-1.0.2-test24'
    $test23 = $test24 -or $runtimeVersion -eq 'patrick-1.0.2-test23'
    $test22 = $test23 -or $runtimeVersion -eq 'patrick-1.0.2-test22'
    $test21 = $test22 -or $runtimeVersion -eq 'patrick-1.0.2-test21'
    $test20 = $test21 -or $runtimeVersion -eq 'patrick-1.0.2-test20'
    $test19 = $test20 -or $runtimeVersion -eq 'patrick-1.0.2-test19'
    $test18 = $test19 -or $runtimeVersion -eq 'patrick-1.0.2-test18'
    if ($test19 -and !$PrepareShaders) {
        . "$PSScriptRoot\dev\test1\Storage.ps1"
        $priorityFile=Join-Path $cacheRoot 'patrick-priority19.txt'
        Assert-PlainPath $priorityFile
        $values.PATRICK_PRIORITY19=$priorityFile
    }
    # All of these generations share the same repair, replay and blocking contract.
    $test17 = $Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt") -and
        (Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt") -in 'patrick-1.0.2-test17','patrick-1.0.2-test18','patrick-1.0.2-test19','patrick-1.0.2-test20','patrick-1.0.2-test21','patrick-1.0.2-test22','patrick-1.0.2-test23','patrick-1.0.2-test24','patrick-1.0.2-test25','patrick-1.0.2-test26','patrick-1.0.2-test27','patrick-1.0.2-test28','patrick-1.0.2-test29','patrick-1.0.2-test30','patrick-1.0.2-test31','patrick-1.0.2-test32','patrick-1.0.2-test33','patrick-1.0.2-test34','patrick-1.0.2-test35','patrick-1.0.2-test36','patrick-1.0.2-test37','patrick-1.0.2-test38','patrick-1.0.2-test39','patrick-1.0.2-test40','patrick-1.0.2-test41','patrick-1.0.2-test42','patrick-1.0.2-test43','patrick-1.0.2-test44','patrick-1.0.2-test45','patrick-1.0.2-test46','patrick-1.0.2-test47','patrick-1.0.2-test48','patrick-1.0.2-test49','patrick-1.0.2-test50','patrick-1.0.2-test51','patrick-1.0.2-test52','patrick-1.0.2-test53','patrick-1.0.2-test54','patrick-1.0.2-test55','patrick-1.0.2-test56','patrick-1.0.2-test57','patrick-1.0.2-test58','patrick-1.0.2-test59','patrick-1.0.2-test60','patrick-1.0.2-test61','patrick-1.0.2-test62'
    $test16 = $Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt") -and
        (Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test16'
    $test15 = $Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt") -and
        (Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test15'
    $test14 = $Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt") -and
        (Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test14'
    $test13 = $Trial -eq 'PatrickUnified' -and (Test-Path -LiteralPath "$RuntimeRoot\VERSION.txt") -and
        (Get-Content -LiteralPath "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test13'
    $values.PATRICK_TRIAL = $Trial
    $preparationRoot=$cacheRoot
    if ($Repair17) {
        if (!$test17 -or !$PrepareShaders) { throw 'Repair requires shader preparation for Test 17 or later.' }
        $preparationRoot=Join-Path $RuntimeRoot 'Preload17'
    }
    if ($test17) {
        # The diagnostic selected only 12 of 60,627 entries with drawn replay.
        # Hold the menu for full replay and wait for unseen first-use draws.
        $values.LARP_LAZY_PIPELINES='0'
        $values.LARP_LAZY_DRAWN_REPLAY='0'
        $values.LARP_LAZY_COMPUTE='0'
        $values.LARP_NO_HOLD='0'
        $values.LARP_WAIT_PIPELINES='1'
    }
    if ($Replay28 -or $Replay29) {
        # The only scan input is the captured shader stream. The title
        # folder is used to locate settings, never as a search fallback.
        if (!$GameExe -or ![IO.File]::Exists($GameExe)) { throw 'Select a valid game executable first.' }
        $values.LARP_GAME_DIR=[IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($GameExe))
        foreach ($key in 'PATRICK_ASSET_CACHE','PATRICK_ASSET_REPORT','PATRICK_PAIRS16','PATRICK_REFRESH22',
            'PATRICK_CHECK_DELTA28','PATRICK_RETIRE_VERIFY28','PATRICK_RETIRE_ROOT28') {
            $values[$key]=$null
        }
    } elseif ($test16 -or $test17) {
        . "$PSScriptRoot\dev\test1\Storage.ps1"
        $assets=Join-Path $cacheRoot 'PatrickLayouts16'
        Assert-PlainPath $assets
        $values.PATRICK_ASSET_CACHE=$null
        $values.PATRICK_ASSET_REPORT=$null
        $values.PATRICK_PAIRS16=$null
        $pairFile=Join-Path $preparationRoot 'patrick-pairs16.csv'
        Assert-PlainPath $pairFile
        if (Test-Path -LiteralPath $pairFile -PathType Leaf) { $values.PATRICK_PAIRS16=$pairFile }
        if ($PrepareShaders) {
            $values.PATRICK_ASSET_REPORT=Join-Path $preparationRoot 'patrick-assets16.csv'
        } elseif ($ProfileGpu) {
            $values.PATRICK_ASSET_REPORT=Join-Path $RuntimeRoot 'logs\native.assets.csv'
        }
        if ($values.PATRICK_ASSET_REPORT) { Assert-PlainPath $values.PATRICK_ASSET_REPORT }
        if ($PrepareShaders -or $env:PATRICK_ASSET16_DISABLE -ne '1') {
            if ($PrepareShaders) {
                $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($assets))
                $reserve = if ($test17) { 512MB } else { 256MB }
                if ($drive.AvailableFreeSpace -gt $reserve) {
                    [void][IO.Directory]::CreateDirectory($assets)
                    Write-Host 'Building compatible mesh layouts from local shader pairs during the scan.'
                } else { Write-Warning 'Skipping optional layout generation due to low disk space.' }
            }
            if (Test-Path -LiteralPath $assets -PathType Container) {
                if ($test17) {
                    . "$PSScriptRoot\dev\test17\Cache.ps1"
                    if ($test18) {
                        Assert-PlainPath $assets
                        $count=0
                        if (!$PrepareShaders) {
                            foreach ($dir in [IO.Directory]::EnumerateDirectories($assets)) {
                                Assert-PlainPath $dir
                                if ((Split-Path $dir -Leaf) -cnotmatch '^[a-f0-9]{2}$') { continue }
                                foreach ($file in [IO.Directory]::EnumerateFiles($dir)) {
                                    if ([IO.Path]::GetFileName($file) -cnotmatch '^[a-f0-9]{62}$') { continue }
                                    Assert-PlainPath $file
                                    if ([IO.FileInfo]::new($file).Length -gt 32) { $count=1; break }
                                }
                                if ($count) { break }
                            }
                        }
                    } else { $count=(Get-PatrickLayouts17 $cacheRoot).Assets }
                } else { $count=(Get-PlainFiles $assets | Measure-Object).Count }
                if (!$test17 -or $PrepareShaders -or $count -gt 0) { $values.PATRICK_ASSET_CACHE=$assets }
            }
        }
    }
    if ($Trial -in 'Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') {
        # Identical per-shader profile selection during preload and gameplay.
        # Let the translator register and fingerprint the resolved policies.
        $values.LARP_SHADER_PROFILES = $null
        if ($Trial -ne 'Foundation') {
            $hot = '39f0e9aeb156a61c','22f4971293b8fdcc','776d835da5ffa646','fd46520032208bed','87df99711607dd60'
            if ($Trial -eq 'Performance') {
                $hot += '8bbcbda6008eaa37','2dc364df5d3278b8','191ecaed66eea3b1'
            }
            $values.LARP_SHADER_PROFILES = ($hot | ForEach-Object { "$_=balancedremat" }) -join ','
        }
    }
    $values.LARP_CARD_TIMES = [string][int]$ProfileGpu.IsPresent
    $values.LARP_BENCH_CPU = '1'
    $values.LARP_BENCH_CSV = Join-Path $RuntimeRoot 'logs\native.csv'
    $values.LARP_AIM_VIGNETTE = $null
    $values.LARP_DEPTH_OF_FIELD = $null
    if ($Trial -in 'Control','Throughput','Room','Atlas','Trace','FullHD') { $values.LARP_RESOLUTION = '1920x1080' }
    if ($Trial -in 'Anchor','Batch','Steady','Cascade','Inspect','Surface','Replay','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') {
        $values.LARP_RESOLUTION = '1920x1080'
        $values.LARP_INDIRECT_ADAPTIVE_SPLIT = [string][int]($Trial -in 'Batch','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified')
        $values.LARP_CARD_MESH_PIPELINES = [string][int]($ProfileGpu -and !$CoarseGpu)
        $values.PATRICK_MARKER_FILE = $null
        if ($Trial -in 'Replay','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') {
            $values.PATRICK_VARIANTS = Join-Path $cacheRoot 'patrick-variants.csv'
            $values.PATRICK_MISS_LOG = $null
            if (!$PrepareShaders) {
                $values.PATRICK_MISS_LOG = Join-Path $RuntimeRoot 'logs\shader-misses.csv'
            }
        }
        if (!$PrepareShaders -and ($Trial -in 'Inspect','Surface' -or $TraceBindings)) {
            $values.PATRICK_MARKER_FILE = Join-Path (Split-Path $RuntimeRoot -Parent) 'Capture\trace-ms.txt'
        }
    }
    if ($Trial -in 'NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') {
        # The title's own AA path reads a rational render scale.
        if (!$eight -and $Trial -ne 'NativeControl') {
            # Retain only base graphics pipelines while physical and commit
            # pressure checks permit, with an 8 GiB system memory floor.
            $values.LARP_KEEP_GRAPHICS_PIPELINES = 'base'
            $values.LARP_KEEP_MIN_FREE_MB = '8192'
        }
        if ($StartupCheck) {
            if ($Trial -ne 'NativeControl' -or $PrepareShaders) { throw 'Invalid startup check' }
            # Keep the Test 6 FSR defaults and remove inherited overrides for this child only.
            $values.LARP_RENDER_SCALE = $null
        } else {
            $values.LARP_UPSCALER = 'off'
            $values.LARP_RENDER_SCALE = '1/1'
            $values.LARP_UPSCALER_SCALE = '1.0'
        }
        if ($test62) {
            # Leave geometry inputs, shadow draws and the asset cache contract intact.
            $values.LARP_AMBIENT='0.60'
            $values.LARP_AMBIENT_CHROMA_SCRUB='1'
            $values.LARP_AMBIENT_PROBE_GRID='64'
            $values.LARP_AMBIENT_AO_TAPS='8'
            $values.LARP_AMBIENT_SHADE='0.70,0.6'
            if ($env:PATRICK_NAVI62 -eq '1') {
                $values.LARP_FSR_PATH=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test62\FidelityFX-v2.4.0'
                $values.LARP_UPSCALER='fsr'
                $values.LARP_UPSCALER_SCALE='0.6666667'
                $values.LARP_RENDER_SCALE=$null
            }
        }
        $values.PATRICK_SEGMENTS = Join-Path (Split-Path $RuntimeRoot -Parent) 'Capture\markers.csv'
        if ($eight) {
            $values.LARP_KEEP_GRAPHICS_PIPELINES = 'off'
            $values.LARP_KEEP_MIN_FREE_MB = $null
            $values.LARP_PRELOAD_NO_DEPTH = if ($test17) { 'all' } else { 'auto' }
            $values.LARP_AMBIENT_FAST_RESOLVE = '1'
            $values.LARP_AMBIENT_COHERENT_GATHER = '1'
            $values.LARP_STREAM_PRESSURE_MARGIN_PCT = '16'
            $values.LARP_COPY_ADMIT_RESERVE_MB = '1024'
            if ($test15 -or $test16 -or $test17) { $values.LARP_HOST_RAM_FLOOR_MB = '6144' }
            if ($test14 -or $test15 -or $test16 -or $test17) {
                # Use the same individually keyed translations in preload and play.
                $values.LARP_SHADER_PROFILES += ',8bbcbda6008eaa37=balancedsinkremat,915ed81ea580a276=balancedsinkremat,2dc364df5d3278b8=balancedsinkremat,940c2635dc1312f4=balancedsinkremat'
                $values.LARP_IDLE_INDIRECT_CAP_MB = '8'
            }
            if ($test13 -or $test14 -or $test15 -or $test16 -or $test17) {
                # Shorten live ranges on ActivateRays without enabling wide loads.
                # The same keyed policy is sent to both prepare-shaders and play.
                $values.LARP_SHADER_PROFILES = $values.LARP_SHADER_PROFILES.Replace(
                    '39f0e9aeb156a61c=balancedremat','39f0e9aeb156a61c=balancedsinkremat')
            }
            if ($Trial -eq 'PatrickBoost') {
                # Keep 39f0 stable. Target the next three measured compute programs.
                $values.LARP_SHADER_PROFILES += ',8bbcbda6008eaa37=balancedremat,df11dcd012cd7382=balancedremat,2dc364df5d3278b8=balancedremat'
            }
            if ($Trial -eq 'PatrickTune') {
                # Matched Core policy except for ScreenProbes ActivateRays.
                $values.LARP_SHADER_PROFILES = $values.LARP_SHADER_PROFILES.Replace('39f0e9aeb156a61c=balancedremat','39f0e9aeb156a61c=balanced')
            }
        }
        if ($Trial -eq 'PatrickRender') {
            $values.LARP_AMBIENT_FAST_RESOLVE = '1'
            $values.LARP_AMBIENT_COHERENT_GATHER = '1'
            $values.LARP_STREAM_PRESSURE_MARGIN_PCT = '16'
            $values.LARP_COPY_ADMIT_RESERVE_MB = '1024'
            $values.LARP_SHADER_PROFILES = ($hot | ForEach-Object {
                if ($_ -in '39f0e9aeb156a61c','22f4971293b8fdcc') { "$_=balancedsinkrematwide" }
                else { "$_=balancedremat" }
            }) -join ','
        }
    }
    if ($Trial -eq 'Scale') { $values.LARP_RESOLUTION = '1280x720' }
    if ($Trial -eq 'Focus') { $values.LARP_AIM_VIGNETTE = 'off' }
    if ($Trial -eq 'Depth') { $values.LARP_DEPTH_OF_FIELD = 'off' }
    if ($PrepareShaders) {
        $values.LARP_BENCH_CPU = $null
        $values.LARP_BENCH_CSV = $null
    }
}
$envNames = @($values.Keys | Sort-Object) + @('LARP_GPU_TIMING')
$old = @{}
foreach ($name in $envNames) { $old[$name] = [Environment]::GetEnvironmentVariable($name,'Process') }
try {
    foreach ($name in $envNames) {
        if ($name -eq 'LARP_GPU_TIMING') {
            [Environment]::SetEnvironmentVariable($name, $(if($GpuTiming){'1'}else{$null}), 'Process')
        } else {
            [Environment]::SetEnvironmentVariable($name,$values[$name],'Process')
        }
    }
    if ($PrepareShaders) {
        if (!$GameExe -or !(Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw 'Select a valid game executable first.' }
        if (Get-Process -Name vodka -ErrorAction SilentlyContinue) { throw 'Close the running runtime before preparing shaders.' }
        if ($Trial) {
            . "$PSScriptRoot\dev\test1\Storage.ps1"
            . "$PSScriptRoot\dev\test1\Preload.ps1"
            if ($Replay29) {
                $replayFile=[IO.Path]::GetFullPath((Join-Path $RuntimeRoot 'replay29-input.bin'))
                Invoke-ShaderWarmup $exe (Split-Path -Parent $GameExe) $RuntimeRoot $preparationRoot $Trial $Console -ReplayFile28 $replayFile -Delta29
            } elseif ($Replay28) {
                $replayFile=[IO.Path]::GetFullPath((Join-Path $cacheRoot 'pipelines\created-shaders.bin'))
                Invoke-ShaderWarmup $exe (Split-Path -Parent $GameExe) $RuntimeRoot $preparationRoot $Trial $Console -ReplayFile28 $replayFile
            } else {
                Invoke-ShaderWarmup $exe (Split-Path -Parent $GameExe) $RuntimeRoot $preparationRoot $Trial $Console
            }
            return
        }
        & $exe prepare-shaders --console $Console (Split-Path -Parent $GameExe)
        if ($LASTEXITCODE -ne 0) { throw "Shader preparation failed: $LASTEXITCODE" }
        return
    }
    $logDir = Join-Path $RuntimeRoot 'logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $manifest = Join-Path $logDir "patrick-test16-profile-$stamp.txt"
    if ($values.ContainsKey('PATRICK_SEGMENTS')) {
        if ($Trial -eq 'PatrickUnified') {
            $unified = if ($test62) { 62 } elseif ($test61) { 61 } elseif ($test60) { 60 } elseif ($test59) { 59 } elseif ($test58) { 58 } elseif ($test57) { 57 } elseif ($test56) { 56 } elseif ($test55) { 55 } elseif ($test54) { 54 } elseif ($test53) { 53 } elseif ($test52) { 52 } elseif ($test51) { 51 } elseif ($test50) { 50 } elseif ($test49) { 49 } elseif ($test48) { 48 } elseif ($test47) { 47 } elseif ($test46) { 46 } elseif ($test45) { 45 } elseif ($test44) { 44 } elseif ($test43) { 43 } elseif ($test42) { 42 } elseif ($test41) { 41 } elseif ($test40) { 40 } elseif ($test39) { 39 } elseif ($test38) { 38 } elseif ($test37) { 37 } elseif ($test36) { 36 } elseif ($test35) { 35 } elseif ($test34) { 34 } elseif ($test33) { 33 } elseif ($test32) { 32 } elseif ($test31) { 31 } elseif ($test30) { 30 } elseif ($test29) { 29 } elseif ($test28) { 28 } elseif ($test27) { 27 } elseif ($test26) { 26 } elseif ($test25) { 25 } elseif ($test24) { 24 } elseif ($test23) { 23 } elseif ($test22) { 22 } elseif ($test21) { 21 } elseif ($test20) { 20 } elseif ($test19) { 19 } elseif ($test18) { 18 } elseif ($test17) { 17 } elseif ($test16) { 16 } elseif ($test15) { 15 } elseif ($test14) { 14 } elseif ($test13) { 13 } elseif ((Test-Path "$RuntimeRoot\VERSION.txt") -and (Get-Content "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test12') { 12 } elseif ((Test-Path "$RuntimeRoot\VERSION.txt") -and (Get-Content "$RuntimeRoot\VERSION.txt") -eq 'patrick-1.0.2-test11') { 11 } else { 10 }
            $manifest = Join-Path $logDir "patrick-test$unified-profile-$stamp.txt"
            $display62=if ($test62 -and $env:PATRICK_NAVI62 -eq '1') { 'FSR Quality requested, 1280x720 to 1920x1080' } else { 'Native 1920x1080' }
            Write-Host "Patrick Unified | Test $unified | $display62"
        } elseif ($nine) {
            $manifest = Join-Path $logDir "patrick-test9-profile-$stamp.txt"
            Write-Host "Patrick Render + Patrick Mesh + Patrick Pipeline | Test 9 | $Trial | native 1920x1080"
        } elseif ($eight) {
            $manifest = Join-Path $logDir "patrick-test8-profile-$stamp.txt"
            Write-Host "Patrick Render + Patrick Mesh | Test 8 | $Trial | native 1920x1080"
        } else {
        $manifest = Join-Path $logDir "patrick-test7-profile-$stamp.txt"
        if ($StartupCheck) { Write-Host 'Test 7 startup check | Test 6 display settings | exit after loading your save' }
        else { Write-Host "Patrick Test 7 | $Trial | 1920x1080 at 1:1 requested | verify resolution.csv" }
        }
    }
    $gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Basic Display|Microsoft' } | Select-Object -First 1
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $computer = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($null -eq $gpu) { $gpu = [pscustomobject]@{Name='unavailable'; DriverVersion='unavailable'} }
    if ($null -eq $cpu) { $cpu = [pscustomobject]@{Name='unavailable'} }
    if ($null -eq $computer) { $computer = [pscustomobject]@{TotalPhysicalMemory='unavailable'} }
    @(
        "Patrick runtime profile / $Trial"
        "StartedLocal=$((Get-Date).ToString('o'))"
        "RuntimeSHA256=$((Get-FileHash $exe -Algorithm SHA256).Hash)"
        "RuntimeBytes=$((Get-Item $exe).Length)"
        "BuildManifest=$(Join-Path $RuntimeRoot 'test16-runtime-build.txt')"
        "GPU=$($gpu.Name)"
        "Driver=$($gpu.DriverVersion)"
        "CPU=$($cpu.Name)"
        "OS=$([Environment]::OSVersion.VersionString)"
        "RAMBytes=$($computer.TotalPhysicalMemory)"
        "Console=$Console"
        "MeshMode=$MeshMode"
        "Tuning=$Tuning"
        "StreamBudgetMiB=$(if($StreamBudget){$StreamBudget}else{'automatic'})"
        "CardBudgetMiB=$(if($CardBudget){$CardBudget}else{'automatic'})"
        'ShadowMode=0'
        $(if ($env:PATRICK_SPEED35) { "SpeedMode=$env:PATRICK_SPEED35" })
        'LARP_PS_KEEP_WATERFALL=1 (RDNA1 pixel-shader waterfall preservation; included in shader-cache switch fingerprint)'
        "SettingsPath=$(if($settings){$settings.FullName}else{'first launch; no existing settings'})"
        "SettingsSHA256=$(if($settings){(Get-FileHash $settings.FullName -Algorithm SHA256).Hash}else{'unavailable'})"
        'Environment:'
    ) + @($envNames | ForEach-Object { "$_=$([Environment]::GetEnvironmentVariable($_,'Process'))" }) |
        Set-Content -LiteralPath $manifest -Encoding UTF8

    if ($Trial) { Write-Host "1.0.2 / $Trial / GPU zones: $ProfileGpu" -ForegroundColor Cyan }
    Write-Host "Patrick $Tuning | output $($values.LARP_RESOLUTION) | texture drop $($values.LARP_TEXTURE_DETAIL) | draw scale $($values.LARP_DRAW_SCALE)"
    if ($Tuning -eq 'Reference') { Write-Host 'Reference: original Test 16 Release memory policy.' }
    if ($lowTargets) { Write-Host 'Graphics overrides apply to this run. In-game settings changes will be reverted on exit.' }
    if ($test62) {
        Write-Host "Test 62    Mesh and lighting comparison    $display62    Frame generation off"
    }
    elseif ($test61) {
        Write-Host "Test 61    Road and guardrail candidates    Native 1080p"
    }
    elseif ($test60) {
        Write-Host "Test 60    Static geometry and road candidates    Native 1080p"
    }
    elseif ($test59) {
        Write-Host "Test 59    Indirect mesh pixel comparisons    Native 1080p"
    }
    elseif ($test58) {
        Write-Host "Test 58    Offscreen GPU test of indirect mesh orientation    Native 1080p"
    }
    elseif ($test57) {
        Write-Host "Test 57    Indirect draw coverage and input checks    Native 1080p"
    }
    elseif ($test56) {
        Write-Host "Test 56    Independent pose and perspective tests    Native 1080p"
    }
    elseif ($test55) {
        Write-Host "Test 55    Surface reconstruction and mesh targets    Native 1080p"
    }
    elseif ($test54) {
        Write-Host "Test 54    Static geometry and surface layers    Native 1080p"
    }
    elseif ($test53) {
        Write-Host "Test 53    Static geometry and surface reconstruction    Native 1080p"
    }
    elseif ($test52) {
        Write-Host "Test 52    Static geometry and surface reconstruction    Native 1080p"
    }
    elseif ($test51) {
        Write-Host "Test 51    Stored geometry and surface input tracking    Native 1080p"
    }
    elseif ($test50) {
        Write-Host "Test 50    High-precision mesh reconstruction and compute tracing    Native 1080p"
    }
    elseif ($test49) {
        Write-Host "Test 49    Stored mesh projection and compute tracing    Native 1080p"
    }
    elseif ($test48) {
        Write-Host "Test 48    Independent mesh projection and compute tracing    Native 1080p"
    }
    elseif ($test47) {
        Write-Host "Test 47    Geometry inputs and cross-launch templates    Native 1080p"
    }
    elseif ($test46) {
        Write-Host "Test 46    Mesh templates and bounded input reads    Native 1080p"
    }
    elseif ($test45) {
        Write-Host "Test 45    Verified mesh inputs and cached geometry    Native 1080p"
    }
    elseif ($test44) {
        Write-Host "Test 44    Direct geometry replay and input verification    Native 1080p"
    }
    elseif ($test43) {
        Write-Host "Test 43    Verify inputs and replay confirmed meshes    Native 1080p"
    }
    elseif ($test42) {
        $arm42=if ($env:PATRICK_STORED42 -eq '1') { 'Candidate' } elseif ($env:PATRICK_STORED42 -eq '0') { 'Control' } else { 'Prepare' }
        Write-Host "Test 42    Stored meshes $arm42    Shared indexing and compute    Native 1080p"
    }
    elseif ($test41) {
        $static41=if ($env:PATRICK_STATIC41 -eq '1') { 'Candidate' } elseif ($env:PATRICK_STATIC41 -eq '0') { 'Control' } else { 'Prepare' }
        Write-Host "Test 41    Stored geometry $static41    Shared compute    Native 1080p    Full effects"
    }
    elseif ($test40) {
        $compute40=if ($env:PATRICK_COMPUTE40 -eq '1') { 'Candidate' } else { 'Control' }
        Write-Host "Test 40    Compute $compute40    Shared rendering    Native 1080p    Full effects"
    }
    elseif ($test39) {
        $compute39=if ($env:PATRICK_COMPUTE39 -eq '1') { 'Candidate' } else { 'Control' }
        Write-Host "Test 39    Compute $compute39    Shared rendering    Native 1080p    Full effects"
    }
    elseif ($env:PATRICK_BUILD38) {
        Write-Host "Test 38    Early selection $env:PATRICK_GATE38    Native 1080p    Full effects"
    }
    elseif ($env:PATRICK_COMPUTE37) {
        Write-Host "Test 37    Stored geometry requested $env:PATRICK_ROADS37    Full lighting and shadows"
    }
    elseif ($env:PATRICK_KERNEL36) { Write-Host 'Test 36    Candidate    Full-rate effects and shadows' }
    elseif ($env:PATRICK_SPEED35) { Write-Host "Test 35    $env:PATRICK_SPEED35    Combined mode reduces selected shadow draws." }
    elseif ($fit) { Write-Host "Upload admission ceiling $($values.PATRICK_SPILL_MB) MiB. Full shadow mesh draws retained." }
    Write-Host "GPU timestamp timing: $(if($GpuTiming){'enabled (diagnostic overhead; use only for a separate timing run)'}else{'off for the primary performance run'})"
    Write-Host "Profile manifest: $manifest" -ForegroundColor Yellow
    $launchArgs = @{ Console=$Console; ShadowMode='0' }
    if ($GameExe) { $launchArgs.GameExe=$GameExe }
    if ($DisplayMode) { $launchArgs.DisplayMode=$DisplayMode }
    if ($StreamBudget) { $launchArgs.StreamBudget=$StreamBudget }
    if ($CardBudget) { $launchArgs.CardBudget=$CardBudget }
    $exitCode=0
    # A launch-time edit of the isolated Test 16 settings copy. Restore
    # exact bytes even if the launcher throws. Keep the effective file.
    try {
        if ($lowTargets) {
            $body = [IO.File]::ReadAllText($settings.FullName)
            $keys = @('directional_shadow_quality','local_shadow_quality','volumetrics_quality','volumetrics_lighting_quality','reflection_quality')
            $changed = @()
            foreach ($key in $keys) {
                $pattern = "(?im)^[ \t]*$key[ \t]*=[ \t]*(default|low|medium|high|ultra)[ \t]*(?=\r?$)"
                if ([regex]::Matches($body,$pattern).Count -eq 1) {
                    $body = [regex]::Replace($body,$pattern,"$key = low")
                    $changed += $key
                }
            }
            if ($changed.Count) {
                Copy-Item -LiteralPath $settings.FullName -Destination $backup -ErrorAction Stop
                [IO.File]::WriteAllText($settings.FullName,$body,[Text.UTF8Encoding]::new($false))
            }
            Add-Content $manifest "LowTargets=$($changed -join ',')"
        }
        if ($settings) { Copy-Item -LiteralPath $settings.FullName -Destination (Join-Path $logDir "effective-$stamp.ini") }
        & $launcher @launchArgs
        if ($null -ne $LASTEXITCODE) { $exitCode=$LASTEXITCODE }
    } finally {
        if (Test-Path -LiteralPath $backup) {
            Copy-Item -LiteralPath $backup -Destination $settings.FullName -Force
            Remove-Item -LiteralPath $backup
        }
        Add-Content -LiteralPath $manifest -Value @("FinishedLocal=$((Get-Date).ToString('o'))","ExitCode=$exitCode")
    }
    $global:LASTEXITCODE = $exitCode
    if ($exitCode -ne 0 -and $values.ContainsKey('PATRICK_SEGMENTS')) {
        throw "Patrick $Trial exited with code $exitCode. Keep the Desktop ZIP for diagnosis."
    }
    if ($exitCode -ne 0) { if ($RuntimeRoot -match '[\\/]Test62[\\/]') { throw "Test 62 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test61[\\/]') { throw "Test 61 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test60[\\/]') { throw "Test 60 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test59[\\/]') { throw "Test 59 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test58[\\/]') { throw "Test 58 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test57[\\/]') { throw "Test 57 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test56[\\/]') { throw "Test 56 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test55[\\/]') { throw "Test 55 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test54[\\/]') { throw "Test 54 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test53[\\/]') { throw "Test 53 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test52[\\/]') { throw "Test 52 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test51[\\/]') { throw "Test 51 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test50[\\/]') { throw "Test 50 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test49[\\/]') { throw "Test 49 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test48[\\/]') { throw "Test 48 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test47[\\/]') { throw "Test 47 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test46[\\/]') { throw "Test 46 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test45[\\/]') { throw "Test 45 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test44[\\/]') { throw "Test 44 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test43[\\/]') { throw "Test 43 exited with code $exitCode. Check the Desktop ZIP or use option 4 to recover the run." }
        if ($RuntimeRoot -match '[\\/]Test42[\\/]') { throw "Test 42 exited with code $exitCode. Check the Desktop ZIP or use option 5 to recover the run." }
        throw "Patrick exited with code $exitCode. Check the session logs." }
}
finally {
    foreach ($name in $envNames) { [Environment]::SetEnvironmentVariable($name,$old[$name],'Process') }
}
