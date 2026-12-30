[CmdletBinding()]
param([Parameter(Mandatory)][string]$Run,[Parameter(Mandatory)][string]$Output,[string]$CacheRoot)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$runtime = Join-Path $Run 'Runtime'
$session = Join-Path $Run 'Capture'
if ((Test-Path -LiteralPath $Output) -or (Test-Path -LiteralPath "$Output.zip")) { throw 'Use a fresh report name.' }
[void][IO.Directory]::CreateDirectory($Output)
$status = Join-Path $Output 'status.txt'
$PatrickReport17 = $null
try {
    foreach ($name in 'active-profile.txt','BUILD-ID.txt','test16-runtime-build.txt') {
        Copy-Item -LiteralPath (Join-Path $runtime $name) -Destination $Output
    }
    foreach ($name in 'amd-adlx.csv','amd-status.txt','hardware.csv','hardware-status.txt','continuous.csv','process-memory.csv','events.csv','markers.csv','opening-anchor.csv','presentmon-stderr.txt','capture-status.txt') {
        $file = Join-Path $session $name
        if (Test-Path -LiteralPath $file) { Copy-Item -LiteralPath $file -Destination $Output }
    }
    if (Test-Path "$runtime\patrick-preload.txt") { Copy-Item "$runtime\patrick-preload.txt" -Destination $Output }
    if (Test-Path "$runtime\patrick-assets16.csv") { Copy-Item "$runtime\patrick-assets16.csv" -Destination $Output }
    if ($CacheRoot -and ((Get-Content "$Output\active-profile.txt") -match '^Generation=(?:3[789]|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$')) {
        foreach ($name37 in 'patrick-compile36.txt','patrick-compute37.txt','patrick-compute39.txt','patrick-compute40.txt') {
        $receipt36=Join-Path $CacheRoot $name37
        if ([IO.File]::Exists($receipt36) -and [IO.FileInfo]::new($receipt36).Length -le 2MB) {
            $build36=(Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData).Native
            if ($build36 -cmatch '^[0-9a-f]{40}$' -and (Get-Content -LiteralPath $receipt36 -TotalCount 1) -ceq "Build=$build36") {
                Copy-Item -LiteralPath $receipt36 -Destination $Output
            }
        }
        }
    }
    if ($CacheRoot -and (Get-Content "$Output\active-profile.txt") -contains 'Generation=36') {
        $receipt36=Join-Path $CacheRoot 'patrick-compile36.txt'
        if ([IO.File]::Exists($receipt36) -and [IO.FileInfo]::new($receipt36).Length -le 2MB) {
            $build36=(Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData).Native
            if ($build36 -cmatch '^[0-9a-f]{40}$' -and (Get-Content -LiteralPath $receipt36 -TotalCount 1) -ceq "Build=$build36") {
                Copy-Item -LiteralPath $receipt36 -Destination $Output
            }
        }
    }
    if (Test-Path "$runtime\logs") {
        $generationFlags=Get-Content "$Output\active-profile.txt"
        $test29=($generationFlags -contains 'Generation=29') -or ($generationFlags -contains 'Generation=30') -or ($generationFlags -contains 'Generation=31') -or ($generationFlags -contains 'Generation=32') -or ($generationFlags -contains 'Generation=33') -or ($generationFlags -contains 'Generation=34') -or ($generationFlags -contains 'Generation=35') -or ($generationFlags -contains 'Generation=36') -or ($generationFlags -contains 'Generation=37') -or ($generationFlags -contains 'Generation=38') -or ($generationFlags -contains 'Generation=39') -or ($generationFlags -contains 'Generation=40') -or (($generationFlags -contains 'Generation=41' -or ($generationFlags -contains 'Generation=42' -or ($generationFlags -contains 'Generation=43' -or ($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))))))))))))
        $test28=$test29 -or ($generationFlags -contains 'Generation=28')
        $test27=$test28 -or ($generationFlags -contains 'Generation=27')
        $test26=$test27 -or ($generationFlags -contains 'Generation=26')
        $automatic=$test26 -or ($generationFlags -contains 'Generation=25')
        Get-ChildItem -LiteralPath "$runtime\logs" -File | Where-Object {
            if ($automatic -and $_.Name -like 'patrick-*.txt') {
                if ($test29 -and $_.Name -eq 'patrick-assets29.txt') { return $true }
                if ($test28 -and $_.Name -eq 'patrick-vertex28.txt') { return $true }
                if (($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62') -and $_.Name -eq 'patrick-scene61.txt') { return $true }
                if (($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')) -and $_.Name -eq 'patrick-depth60.txt') { return $true }
                if (($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))) -and $_.Name -eq 'patrick-fields59.txt') { return $true }
                if (($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))) -and $_.Name -eq 'patrick-basis58.txt') { return $true }
                if (($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))) -and $_.Name -in 'patrick-footprint57.txt','patrick-input57.txt') { return $true }
                if (($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))) -and $_.Name -in 'patrick-perspective56.txt','patrick-anchor56.txt') { return $true }
                if (($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))) -and $_.Name -in 'patrick-control55.txt','patrick-indirect55.txt') { return $true }
                if (($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))) -and $_.Name -eq 'patrick-layers54.txt') { return $true }
                if (($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))) -and $_.Name -in 'patrick-precision53.txt','patrick-native53.txt') { return $true }
                if (($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))) -and $_.Name -in 'patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt') { return $true }
                if (($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))) -and $_.Name -in 'patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt') { return $true }
                if (($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))) -and $_.Name -in 'patrick-stream50.txt','patrick-compute50.txt') { return $true }
                if (($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))) -and $_.Name -in 'patrick-proof49.txt','patrick-compute49.txt') { return $true }
                if (($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))))) -and $_.Name -in 'patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt') { return $true }
                if (($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))))) -and $_.Name -in 'patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt') { return $true }
                if (($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))))))) -and $_.Name -in 'patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt') { return $true }
                if (($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))))))) -and $_.Name -in 'patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt') { return $true }
                if (($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))))))))) -and $_.Name -in 'patrick-direct44.txt','patrick-transform44.txt') { return $true }
                if (($generationFlags -contains 'Generation=43' -or ($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))))))))) -and $_.Name -eq 'patrick-device43.txt') { return $true }
                if (($generationFlags -contains 'Generation=42' -or ($generationFlags -contains 'Generation=43' -or ($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))))))))))) -and $_.Name -in 'patrick-pages42.txt','patrick-lineage42.txt','patrick-visibility42.txt') { return $true }
                if (($generationFlags -contains 'Generation=41' -or ($generationFlags -contains 'Generation=42' -or ($generationFlags -contains 'Generation=43' -or ($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62'))))))))))))))))))))) -and $_.Name -in 'patrick-rotation41.txt','patrick-static41.txt','patrick-witness41.txt','patrick-source41.txt') { return $true }
                if (($generationFlags -contains 'Generation=40' -or ($generationFlags -contains 'Generation=41' -or ($generationFlags -contains 'Generation=42' -or ($generationFlags -contains 'Generation=43' -or ($generationFlags -contains 'Generation=44' -or ($generationFlags -contains 'Generation=45' -or ($generationFlags -contains 'Generation=46' -or ($generationFlags -contains 'Generation=47' -or ($generationFlags -contains 'Generation=48' -or ($generationFlags -contains 'Generation=49' -or ($generationFlags -contains 'Generation=50' -or ($generationFlags -contains 'Generation=51' -or ($generationFlags -contains 'Generation=52' -or ($generationFlags -contains 'Generation=53' -or ($generationFlags -contains 'Generation=54' -or ($generationFlags -contains 'Generation=55' -or ($generationFlags -contains 'Generation=56' -or ($generationFlags -contains 'Generation=57' -or ($generationFlags -contains 'Generation=58' -or ($generationFlags -contains 'Generation=59' -or ($generationFlags -contains 'Generation=60' -or ($generationFlags -contains 'Generation=61' -or $generationFlags -contains 'Generation=62')))))))))))))))))))))) -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt','patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt','patrick-source37.txt','patrick-words37.txt','patrick-kernel37.txt','patrick-bank37.txt','patrick-replay37.txt','patrick-residency40.txt','patrick-lanes40.txt','patrick-hot-hits40.txt','patrick-compact40.txt','patrick-mips39.txt','patrick-descriptors39.txt','patrick-descriptor-sites39.txt','patrick-closure38.txt','patrick-queues38.txt','patrick-census38.txt','patrick-bindings38.txt','patrick-edges38.txt','patrick-geometry38.txt','patrick-gates38.txt','patrick-route34.txt') { return $true }
                if ($generationFlags -contains 'Generation=39' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt','patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt','patrick-source37.txt','patrick-words37.txt','patrick-kernel37.txt','patrick-bank37.txt','patrick-replay37.txt','patrick-mips39.txt','patrick-descriptors39.txt','patrick-descriptor-sites39.txt','patrick-closure38.txt','patrick-queues38.txt','patrick-census38.txt','patrick-bindings38.txt','patrick-edges38.txt','patrick-geometry38.txt','patrick-gates38.txt','patrick-route34.txt') { return $true }
                if ($generationFlags -contains 'Generation=38' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt','patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt','patrick-source37.txt','patrick-words37.txt','patrick-kernel37.txt','patrick-bank37.txt','patrick-replay37.txt','patrick-closure38.txt','patrick-queues38.txt','patrick-census38.txt','patrick-bindings38.txt','patrick-edges38.txt','patrick-geometry38.txt','patrick-gates38.txt','patrick-route34.txt') { return $true }
                if ($generationFlags -contains 'Generation=37' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt','patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt','patrick-source37.txt','patrick-words37.txt','patrick-kernel37.txt','patrick-bank37.txt','patrick-replay37.txt') { return $true }
                if ($generationFlags -contains 'Generation=36' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt','patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt') { return $true }
                if ($generationFlags -contains 'Generation=35' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-raster34.txt') { return $true }
                if ($generationFlags -contains 'Generation=34' -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt','patrick-route34.txt','patrick-raster34.txt') { return $true }
                if (($generationFlags -contains 'Generation=32' -or $generationFlags -contains 'Generation=33') -and $_.Name -in 'patrick-gpu31.txt','patrick-gpu32.txt','patrick-compute32.txt') { return $true }
                if ($generationFlags -contains 'Generation=31' -and $_.Name -eq 'patrick-gpu31.txt') { return $true }
                if ($test27 -and $_.Name -in 'patrick-indirect27.txt','patrick-input27.txt','patrick-compute27.txt') { return $true }
                if ($test26 -and $_.Name -in 'patrick-probe26.txt','patrick-geometry26.txt') { return $true }
                $_.Name -match '^patrick-(?:catalog24|static24|objects23|sources24|compute24|pairs23|tiles23|render25|inputs25|history|previous|preload|test(?:25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)-profile-\d{8}-\d{6}-\d{3})\.txt$'
            } else {
                $_.Name -match '^(shader-misses\.csv|native(\.cpu|\.bindings|\.phases|\.assets)?\.csv|larp-.*\.log|patrick-catalog23\.csv|patrick-(catalog|bake|discoveries)24\.csv|patrick-.*\.txt)$'
            }
        } | Copy-Item -Destination $Output
    }
    if ((Get-Content "$Output\active-profile.txt") -match '^Generation=(?:1[123456789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$' -and (Test-Path "$Output\native.csv")) {
        & "$repo\dev\test11\Validate.ps1" -Output $Output
    }
    if ((Get-Content "$Output\active-profile.txt") -match '^Generation=(?:1[789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$') {
        . "$repo\dev\test17\Fast.ps1"
        Write-Host 'Report    Reading frame and CPU counters once...'
        $PatrickReport17 = New-PatrickReport17 -Output $Output
        Write-PatrickStage17 $PatrickReport17 'Read counters'
    }
    if (!(Test-Path "$Output\native.csv")) { Add-Content $status 'INCOMPLETE: native probes missing' }
    if (!(Test-Path "$Output\continuous.csv")) { Add-Content $status 'INCOMPLETE: no PresentMon CSV' }
    if ((Get-Content "$Output\active-profile.txt") -contains 'ProfileGpu=True' -and !(Test-Path "$Output\native.phases.csv")) {
        Add-Content $status 'INCOMPLETE: GPU timestamp results missing'
    }
    if ((Test-Path "$Output\events.csv") -and (Test-Path "$Output\native.csv")) {
        $events = @(Import-Csv "$Output\events.csv")
        if ($events.Count) {
            if ($PatrickReport17) { $frames = $PatrickReport17.Frames }
            else { $frames = @(Import-Csv "$Output\native.csv") }
            $results = foreach ($event in $events) {
                $time = [DateTimeOffset]::Parse($event.UTC).ToUnixTimeMilliseconds()
                $near = @($frames | Where-Object { [math]::Abs([long]$_.utc_ms - $time) -le 2000 })
                $row = [ordered]@{Event=$event.Event; UTC=$event.UTC; Frames=$near.Count; MinNativeHeadroomMiB=$null}
                if ($near.Count -ge 2) {
                    $row.FromUtcMs = $near[0].utc_ms
                    $row.ToUtcMs = $near[-1].utc_ms
                    $vram = @($near | Where-Object { $_.local_budget_bytes -and $_.local_used_bytes })
                    if ($vram.Count) {
                        $margins = @($vram | ForEach-Object { ([long]$_.local_budget_bytes - [long]$_.local_used_bytes)/1MB })
                        $row.MinNativeHeadroomMiB = [math]::Round(($margins | Measure-Object -Minimum).Minimum,1)
                    }
                    $row.SpanMs = [long]$near[-1].utc_ms - [long]$near[0].utc_ms
                    $row.WorstMs = ( ($near | ForEach-Object { [double]$_.frame_us }) | Measure-Object -Maximum ).Maximum / 1000
                    foreach ($key in $near[0].PSObject.Properties.Name) {
                        if ($key -like '*_total') { $row[$key.Replace('_total','_delta')] = [long]$near[-1].$key - [long]$near[0].$key }
                    }
                }
                [pscustomobject]$row
            }
            $results | Sort-Object Frames -Descending | Export-Csv "$Output\event-windows.csv" -NoTypeInformation
        }
    }
    if (Test-Path "$Output\continuous.csv") {
        & "$repo\Mark-Patrick-Test16.ps1" -Session $session -Split
        foreach ($part in (Get-ChildItem -LiteralPath $session -Directory | Where-Object Name -match '^(Opening|Manual\d+)-\d+$')) {
            $csv = Join-Path $part.FullName 'Patrick-Test16-PresentMon.csv'
            if (!(Test-Path $csv)) { continue }
            $dest = Join-Path $Run ("Analysis-" + [guid]::NewGuid().ToString('N'))
            if ($PatrickReport17) { Write-Host "Report    Scoring $($part.Name)..." }
            & "$repo\Collect-Patrick-Test16Results.ps1" -RuntimeRoot $runtime -PresentMonCsv $csv -SceneOutput $dest -ReleaseUserDataRoot "$Run\UserData" -ReportCache $PatrickReport17
            $segment = Join-Path $Output $part.Name
            [void][IO.Directory]::CreateDirectory($segment)
            Get-ChildItem $dest -File | Where-Object {
                $_.Name -match '^(capture-.*\.txt|.*-summary\.csv|.*-windows\.csv|per-second\.csv|hitches\.csv|vram-probes\.csv|gpu-samples\.csv)$'
            } | Copy-Item -Destination $segment
        }
    }
    if ($PatrickReport17) {
        Write-PatrickStage17 $PatrickReport17 'Capture segments'
        $PatrickReport17.LogLines.Clear()
        Write-Host 'Report    Analyzing GPU timings and workloads...'
    }
    $metadata = Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
    if ($metadata.Generation -eq 33 -and $CacheRoot) {
        . "$PSScriptRoot\Storage.ps1"
        $mask33=Join-Path $CacheRoot 'patrick-masks33.txt'
        if ([IO.File]::Exists($mask33) -and [IO.FileInfo]::new($mask33).Length -le 1MB) {
            Assert-PlainPath $mask33
            Copy-Item -LiteralPath $mask33 -Destination $Output
        }
    }
    if ($metadata.Generation -eq 32 -and $CacheRoot) {
        . "$PSScriptRoot\Storage.ps1"
        $mask32=Join-Path $CacheRoot 'patrick-masks32.txt'
        if ([IO.File]::Exists($mask32) -and [IO.FileInfo]::new($mask32).Length -le 1MB) {
            Assert-PlainPath $mask32
            Copy-Item -LiteralPath $mask32 -Destination $Output
        }
    }
    if ($metadata.Generation -in '3','4','5','6','7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot\..\test3\Analyze.ps1" -Output $Output
    } elseif ($metadata.Generation -eq '2') {
        & "$PSScriptRoot\..\test2\Analyze.ps1" -Output $Output
    }
    if ($PatrickReport17) { Write-PatrickStage17 $PatrickReport17 'GPU and workload' }
    if ($metadata.Generation -in '4','5','6','7','8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { & "$PSScriptRoot\..\test4\Audit.ps1" -Output $Output }
    if ($metadata.Generation -in '8','9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $Output
        & "$PSScriptRoot\..\test8\Analyze.ps1" -Output $Output -Session $session
        if ($metadata.Generation -in '9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { & "$PSScriptRoot\..\test9\Analyze.ps1" -Output $Output }
    }
    if ($PatrickReport17) {
        Write-PatrickStage17 $PatrickReport17 'Timeline and memory'
        Write-Host 'Report    Matching frames to assets and compute passes...'
    }
    if ($metadata.Generation -in '13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        & "$PSScriptRoot\..\test$($metadata.Generation)\Analyze.ps1" -Output $Output
    }
    if ($metadata.Generation -eq '12') {
        & "$PSScriptRoot\..\test12\Analyze.ps1" -Output $Output
    }
    if ($metadata.Generation -eq '11') {
        & "$PSScriptRoot\..\test11\Analyze.ps1" -Output $Output
    }
    if ($metadata.Generation -eq '10') {
        & "$PSScriptRoot\..\test10\Analyze.ps1" -Output $Output
    }
    if ($metadata.Generation -eq '7') { & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $Output }
    if ($PatrickReport17) { Write-PatrickStage17 $PatrickReport17 'Detailed analysis' }
    $summaries = @(Get-ChildItem $Output -Recurse -Filter scene-summary.csv)
    if (!$summaries.Count) { Add-Content $status 'INCOMPLETE: no scored segments' }
    else { Add-Content $status 'Review each segment duration. Opening means first 480 seconds, including initial loading.' }
} catch {
    Add-Content $status "INCOMPLETE: $($_.Exception.Message)"
    throw
} finally {
    if (Test-Path "$Output\active-profile.txt") {
        $flags=Get-Content "$Output\active-profile.txt"
        if (($flags -contains 'Generation=19' -or $flags -contains 'Generation=20' -or $flags -contains 'Generation=21' -or $flags -contains 'Generation=22' -or $flags -contains 'Generation=23' -or $flags -contains 'Generation=24' -or $flags -contains 'Generation=25' -or $flags -contains 'Generation=26' -or $flags -contains 'Generation=27' -or $flags -contains 'Generation=28' -or $flags -contains 'Generation=29' -or $flags -contains 'Generation=30' -or $flags -contains 'Generation=31' -or $flags -contains 'Generation=32' -or $flags -contains 'Generation=33' -or $flags -contains 'Generation=34' -or $flags -contains 'Generation=35' -or $flags -contains 'Generation=36' -or $flags -contains 'Generation=37' -or $flags -contains 'Generation=38' -or $flags -contains 'Generation=39' -or $flags -contains 'Generation=40' -or ($flags -contains 'Generation=41' -or ($flags -contains 'Generation=42' -or ($flags -contains 'Generation=43' -or ($flags -contains 'Generation=44' -or ($flags -contains 'Generation=45' -or ($flags -contains 'Generation=46' -or ($flags -contains 'Generation=47' -or ($flags -contains 'Generation=48' -or ($flags -contains 'Generation=49' -or ($flags -contains 'Generation=50' -or ($flags -contains 'Generation=51' -or ($flags -contains 'Generation=52' -or ($flags -contains 'Generation=53' -or ($flags -contains 'Generation=54' -or ($flags -contains 'Generation=55' -or ($flags -contains 'Generation=56' -or ($flags -contains 'Generation=57' -or ($flags -contains 'Generation=58' -or ($flags -contains 'Generation=59' -or ($flags -contains 'Generation=60' -or ($flags -contains 'Generation=61' -or $flags -contains 'Generation=62')))))))))))))))))))))) -and $CacheRoot) {
            $priorityOwner=if ($metadata.Generation -in 31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ShaderCacheOwner=30') { 30 }
                elseif ($metadata.Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ShaderCacheOwner=24') { 24 }
                elseif ($metadata.Generation -in 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ShaderCacheOwner=25') { 25 }
                elseif ($metadata.Generation -in 27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ShaderCacheOwner=26') { 26 }
                elseif ($metadata.Generation -in 28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ShaderCacheOwner=27') { 27 }
                elseif ($metadata.Generation -eq 29 -and $flags -contains 'ShaderCacheOwner=28') { 28 }
                else { $metadata.Generation }
            try { & "$repo\dev\test19\Priority.ps1" -CacheRoot $CacheRoot -Output $Output -Generation $priorityOwner }
            catch { Add-Content $status "Priority update unavailable. $($_.Exception.Message)" }
        }
        if ($flags -match '^Generation=(?:1[23456789]|20|21|22|23|24)$' -and $flags -contains 'Rgp=True') {
            try { & "$PSScriptRoot\..\test12\CollectTrace.ps1" -Session $session -Output $Output -Generation $(if ($flags -contains 'Generation=24') { 24 } elseif ($flags -contains 'Generation=23') { 23 } elseif ($flags -contains 'Generation=22') { 22 } elseif ($flags -contains 'Generation=21') { 21 } elseif ($flags -contains 'Generation=20') { 20 } elseif ($flags -contains 'Generation=19') { 19 } elseif ($flags -contains 'Generation=18') { 18 } elseif ($flags -contains 'Generation=17') { 17 } elseif ($flags -contains 'Generation=16') { 16 } elseif ($flags -contains 'Generation=15') { 15 } elseif ($flags -contains 'Generation=14') { 14 } elseif ($flags -contains 'Generation=13') { 13 } else { 12 }) }
            catch { Add-Content $status "AMD capture warning. $($_.Exception.Message)" }
            if ($flags -contains 'Generation=19' -or $flags -contains 'Generation=20') {
                try { & "$repo\dev\test19\Profile.ps1" -Session $session -Output $Output -Generation $metadata.Generation }
                catch { Add-Content $status "AMD window unavailable. $($_.Exception.Message)" }
            }
        }
    }
    if ($flags -contains 'Generation=21' -or $flags -contains 'Generation=22' -or $flags -contains 'Generation=23' -or $flags -contains 'Generation=24' -or $flags -contains 'Generation=25' -or $flags -contains 'Generation=26' -or $flags -contains 'Generation=27' -or $flags -contains 'Generation=28' -or $flags -contains 'Generation=29' -or $flags -contains 'Generation=30' -or $flags -contains 'Generation=31' -or $flags -contains 'Generation=32' -or $flags -contains 'Generation=33' -or $flags -contains 'Generation=34' -or $flags -contains 'Generation=35' -or $flags -contains 'Generation=36' -or $flags -contains 'Generation=37' -or $flags -contains 'Generation=38' -or $flags -contains 'Generation=39' -or $flags -contains 'Generation=40' -or ($flags -contains 'Generation=41' -or ($flags -contains 'Generation=42' -or ($flags -contains 'Generation=43' -or ($flags -contains 'Generation=44' -or ($flags -contains 'Generation=45' -or ($flags -contains 'Generation=46' -or ($flags -contains 'Generation=47' -or ($flags -contains 'Generation=48' -or ($flags -contains 'Generation=49' -or ($flags -contains 'Generation=50' -or ($flags -contains 'Generation=51' -or ($flags -contains 'Generation=52' -or ($flags -contains 'Generation=53' -or ($flags -contains 'Generation=54' -or ($flags -contains 'Generation=55' -or ($flags -contains 'Generation=56' -or ($flags -contains 'Generation=57' -or ($flags -contains 'Generation=58' -or ($flags -contains 'Generation=59' -or ($flags -contains 'Generation=60' -or ($flags -contains 'Generation=61' -or $flags -contains 'Generation=62')))))))))))))))))))))) {
        try { & "$repo\dev\test$($metadata.Generation)\Profile.ps1" -Session $session -Output $Output }
        catch { Add-Content $status "Capture validation unavailable. $($_.Exception.Message)" }
    }
    if ($PatrickReport17) {
        try {
            & "$repo\dev\test$($metadata.Generation)\Compare-Route.ps1" -Output $Output
            Write-PatrickStage17 $PatrickReport17 'Trace and comparison'
        } catch { Add-Content $status "Comparison unavailable. $($_.Exception.Message)" }
    }
    if ($metadata.Generation -in 28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $flags -contains 'ProfileGpu=True') {
        try { & "$repo\dev\test$($metadata.Generation)\Inputs.ps1" -Output $Output -Cache $CacheRoot }
        catch { Add-Content $status "Input comparison unavailable. $($_.Exception.Message)" }
    }
    if ($CacheRoot -and ($flags -contains 'Generation=24' -or $flags -contains 'Generation=25' -or $flags -contains 'Generation=26' -or $flags -contains 'Generation=27' -or $flags -contains 'Generation=28' -or $flags -contains 'Generation=29' -or $flags -contains 'Generation=30' -or $flags -contains 'Generation=31' -or $flags -contains 'Generation=32' -or $flags -contains 'Generation=33' -or $flags -contains 'Generation=34' -or $flags -contains 'Generation=35' -or $flags -contains 'Generation=36' -or $flags -contains 'Generation=37' -or $flags -contains 'Generation=38' -or $flags -contains 'Generation=39' -or $flags -contains 'Generation=40' -or ($flags -contains 'Generation=41' -or ($flags -contains 'Generation=42' -or ($flags -contains 'Generation=43' -or ($flags -contains 'Generation=44' -or ($flags -contains 'Generation=45' -or ($flags -contains 'Generation=46' -or ($flags -contains 'Generation=47' -or ($flags -contains 'Generation=48' -or ($flags -contains 'Generation=49' -or ($flags -contains 'Generation=50' -or ($flags -contains 'Generation=51' -or ($flags -contains 'Generation=52' -or ($flags -contains 'Generation=53' -or ($flags -contains 'Generation=54' -or ($flags -contains 'Generation=55' -or ($flags -contains 'Generation=56' -or ($flags -contains 'Generation=57' -or ($flags -contains 'Generation=58' -or ($flags -contains 'Generation=59' -or ($flags -contains 'Generation=60' -or ($flags -contains 'Generation=61' -or $flags -contains 'Generation=62')))))))))))))))))))))) -and $flags -contains 'ProfileGpu=True') {
        try {
            $studyArgs=@{}
            if ($metadata.Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { $studyArgs.RanksPath=Join-Path $runtime 'logs\patrick-ranks25.csv' }
            & "$repo\dev\test$($metadata.Generation)\Discovery.ps1" -Cache $CacheRoot -Output $Output @studyArgs
        }
        catch { Add-Content $status "Cross-drive comparison unavailable. $($_.Exception.Message)" }
    }
    if (($flags -contains 'Generation=25' -or $flags -contains 'Generation=26' -or $flags -contains 'Generation=27' -or $flags -contains 'Generation=28' -or $flags -contains 'Generation=29' -or $flags -contains 'Generation=30' -or $flags -contains 'Generation=31' -or $flags -contains 'Generation=32' -or $flags -contains 'Generation=33' -or $flags -contains 'Generation=34' -or $flags -contains 'Generation=35' -or $flags -contains 'Generation=36' -or $flags -contains 'Generation=37' -or $flags -contains 'Generation=38' -or $flags -contains 'Generation=39' -or $flags -contains 'Generation=40' -or ($flags -contains 'Generation=41' -or ($flags -contains 'Generation=42' -or ($flags -contains 'Generation=43' -or ($flags -contains 'Generation=44' -or ($flags -contains 'Generation=45' -or ($flags -contains 'Generation=46' -or ($flags -contains 'Generation=47' -or ($flags -contains 'Generation=48' -or ($flags -contains 'Generation=49' -or ($flags -contains 'Generation=50' -or ($flags -contains 'Generation=51' -or ($flags -contains 'Generation=52' -or ($flags -contains 'Generation=53' -or ($flags -contains 'Generation=54' -or ($flags -contains 'Generation=55' -or ($flags -contains 'Generation=56' -or ($flags -contains 'Generation=57' -or ($flags -contains 'Generation=58' -or ($flags -contains 'Generation=59' -or ($flags -contains 'Generation=60' -or ($flags -contains 'Generation=61' -or $flags -contains 'Generation=62')))))))))))))))))))))) -and $flags -contains 'ProfileGpu=True') {
        try { & "$repo\dev\test$($metadata.Generation)\Bindings.ps1" -Output $Output }
        catch { Add-Content $status "Binding analysis unavailable. $($_.Exception.Message)" }
    }
    if ($metadata.Generation -in '41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $CacheRoot -and $flags -contains 'ProfileGpu=True') {
        # Do not interpret old offsets if the archive was rewritten and the new start is unavailable.
        $steps41=@('Rotation','Roads','RoadBuild')
        if ($metadata.Generation -in '42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { $steps41+='Highlight42' }
        foreach ($step41 in $steps41) {
            try { & "$repo\dev\test$($metadata.Generation)\$step41.ps1" -Output $Output -Cache $CacheRoot }
            catch {
                Add-Content $status "$step41 analysis unavailable. $($_.Exception.Message)"
                if ($step41 -eq 'Rotation') { break }
            }
        }
    }
    if ($metadata.Generation -eq '43') {
        try { & "$repo\dev\test43\Readiness.ps1" -Output $Output }
        catch { Add-Content $status "Input verification report unavailable. $($_.Exception.Message)" }
    }
    if ($metadata.Generation -eq '44') {
        foreach ($step44 in 'Readiness','Direct','Transform') {
            try {
                $args44=@{Output=$Output}
                if ($step44 -eq 'Direct' -and $CacheRoot) { $args44.Cache=$CacheRoot }
                & "$repo\dev\test44\$step44.ps1" @args44
            }
            catch { Add-Content $status "Test 44 $step44 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test44-direct.csv") {
            foreach ($direct44 in @(Import-Csv -LiteralPath "$Output\test44-direct.csv")) {
                if ($direct44.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct44.Segment)    Verified direct skips sampled $($direct44.Verified)    Passed depth $($direct44.Visible)    Unmatched $($direct44.Unmatched)"
                } else { Write-Host "Patrick Render    Direct evidence $($direct44.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '45') {
        foreach ($step45 in 'Readiness','Direct','Transform','Coverage','Motion','Witness') {
            try {
                $args45=@{Output=$Output}
                if ($step45 -eq 'Direct' -and $CacheRoot) { $args45.Cache=$CacheRoot }
                & "$repo\dev\test45\$step45.ps1" @args45
            }
            catch { Add-Content $status "Test 45 $step45 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test45-direct.csv") {
            foreach ($direct45 in @(Import-Csv -LiteralPath "$Output\test45-direct.csv")) {
                if ($direct45.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct45.Segment)    Verified direct skips sampled $($direct45.Verified)    Passed depth $($direct45.Visible)    Unmatched $($direct45.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct45.VerifiedPrior)    Verified this session    $($direct45.VerifiedOnline)    Rejected    $($direct45.Invalid)"
                    if ([int]$direct45.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct45.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '46') {
        foreach ($step46 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow') {
            try {
                $args46=@{Output=$Output}
                if ($step46 -eq 'Direct' -and $CacheRoot) { $args46.Cache=$CacheRoot }
                & "$repo\dev\test46\$step46.ps1" @args46
            }
            catch { Add-Content $status "Test 46 $step46 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test46-direct.csv") {
            foreach ($direct46 in @(Import-Csv -LiteralPath "$Output\test46-direct.csv")) {
                if ($direct46.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct46.Segment)    Verified direct skips sampled $($direct46.Verified)    Passed depth $($direct46.Visible)    Unmatched $($direct46.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct46.VerifiedPrior)    Verified this session    $($direct46.VerifiedOnline)    Rejected    $($direct46.Invalid)"
                    if ([int]$direct46.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct46.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '47') {
        foreach ($step47 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots') {
            try {
                $args47=@{Output=$Output}
                if ($step47 -eq 'Direct' -and $CacheRoot) { $args47.Cache=$CacheRoot }
                & "$repo\dev\test47\$step47.ps1" @args47
            }
            catch { Add-Content $status "Test 47 $step47 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test47-direct.csv") {
            foreach ($direct47 in @(Import-Csv -LiteralPath "$Output\test47-direct.csv")) {
                if ($direct47.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct47.Segment)    Verified direct skips sampled $($direct47.Verified)    Passed depth $($direct47.Visible)    Unmatched $($direct47.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct47.VerifiedPrior)    Verified this session    $($direct47.VerifiedOnline)    Rejected    $($direct47.Invalid)"
                    if ([int]$direct47.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct47.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '48') {
        foreach ($step48 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48') {
            try {
                $args48=@{Output=$Output}
                if ($step48 -eq 'Direct' -and $CacheRoot) { $args48.Cache=$CacheRoot }
                & "$repo\dev\test48\$step48.ps1" @args48
            }
            catch { Add-Content $status "Test 48 $step48 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test48-direct.csv") {
            foreach ($direct48 in @(Import-Csv -LiteralPath "$Output\test48-direct.csv")) {
                if ($direct48.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct48.Segment)    Verified direct skips sampled $($direct48.Verified)    Passed depth $($direct48.Visible)    Unmatched $($direct48.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct48.VerifiedPrior)    Verified this session    $($direct48.VerifiedOnline)    Rejected    $($direct48.Invalid)"
                    if ([int]$direct48.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct48.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '49') {
        foreach ($step49 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Proof49') {
            try {
                $args49=@{Output=$Output}
                if ($step49 -eq 'Direct' -and $CacheRoot) { $args49.Cache=$CacheRoot }
                & "$repo\dev\test49\$step49.ps1" @args49
            }
            catch { Add-Content $status "Test 49 $step49 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test49-direct.csv") {
            foreach ($direct49 in @(Import-Csv -LiteralPath "$Output\test49-direct.csv")) {
                if ($direct49.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct49.Segment)    Verified direct skips sampled $($direct49.Verified)    Passed depth $($direct49.Visible)    Unmatched $($direct49.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct49.VerifiedPrior)    Verified this session    $($direct49.VerifiedOnline)    Rejected    $($direct49.Invalid)"
                    if ([int]$direct49.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct49.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '50') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        foreach ($step50 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50') {
            try {
                $args50=@{Output=$Output}
                if ($step50 -eq 'Direct' -and $CacheRoot) { $args50.Cache=$CacheRoot }
                & "$repo\dev\test50\$step50.ps1" @args50
            }
            catch { Add-Content $status "Test 50 $step50 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test50-direct.csv") {
            foreach ($direct50 in @(Import-Csv -LiteralPath "$Output\test50-direct.csv")) {
                if ($direct50.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct50.Segment)    Verified direct skips sampled $($direct50.Verified)    Passed depth $($direct50.Visible)    Unmatched $($direct50.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct50.VerifiedPrior)    Verified this session    $($direct50.VerifiedOnline)    Rejected    $($direct50.Invalid)"
                    if ([int]$direct50.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct50.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '51') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated51=@{}
        foreach ($step51 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51') {
            try {
                $args51=@{Output=$Output}
                if ($step51 -in 'Stream50','Device51','Clipping51','Attrs51') { $args51.Validated51=$validated51 }
                if ($step51 -eq 'Direct' -and $CacheRoot) { $args51.Cache=$CacheRoot }
                & "$repo\dev\test51\$step51.ps1" @args51
            }
            catch { Add-Content $status "Test 51 $step51 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test51-direct.csv") {
            foreach ($direct51 in @(Import-Csv -LiteralPath "$Output\test51-direct.csv")) {
                if ($direct51.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct51.Segment)    Verified direct skips sampled $($direct51.Verified)    Passed depth $($direct51.Visible)    Unmatched $($direct51.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct51.VerifiedPrior)    Verified this session    $($direct51.VerifiedOnline)    Rejected    $($direct51.Invalid)"
                    if ([int]$direct51.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct51.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '52') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated52=@{}
        foreach ($step52 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52') {
            try {
                $args52=@{Output=$Output}
                if ($step52 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52') { $args52.Validated51=$validated52 }
                if ($step52 -eq 'Direct' -and $CacheRoot) { $args52.Cache=$CacheRoot }
                & "$repo\dev\test52\$step52.ps1" @args52
            }
            catch { Add-Content $status "Test 52 $step52 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test52-direct.csv") {
            foreach ($direct52 in @(Import-Csv -LiteralPath "$Output\test52-direct.csv")) {
                if ($direct52.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct52.Segment)    Verified direct skips sampled $($direct52.Verified)    Passed depth $($direct52.Visible)    Unmatched $($direct52.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct52.VerifiedPrior)    Verified this session    $($direct52.VerifiedOnline)    Rejected    $($direct52.Invalid)"
                    if ([int]$direct52.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct52.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '53') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated53=@{}
        foreach ($step53 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53') {
            try {
                $args53=@{Output=$Output}
                if ($step53 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53') { $args53.Validated51=$validated53 }
                if ($step53 -eq 'Direct' -and $CacheRoot) { $args53.Cache=$CacheRoot }
                & "$repo\dev\test53\$step53.ps1" @args53
            }
            catch { Add-Content $status "Test 53 $step53 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test53-direct.csv") {
            foreach ($direct53 in @(Import-Csv -LiteralPath "$Output\test53-direct.csv")) {
                if ($direct53.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct53.Segment)    Verified direct skips sampled $($direct53.Verified)    Passed depth $($direct53.Visible)    Unmatched $($direct53.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct53.VerifiedPrior)    Verified this session    $($direct53.VerifiedOnline)    Rejected    $($direct53.Invalid)"
                    if ([int]$direct53.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct53.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '54') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated54=@{}
        foreach ($step54 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54') {
            try {
                $args54=@{Output=$Output}
                if ($step54 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54') { $args54.Validated51=$validated54 }
                if ($step54 -eq 'Direct' -and $CacheRoot) { $args54.Cache=$CacheRoot }
                & "$repo\dev\test54\$step54.ps1" @args54
            }
            catch { Add-Content $status "Test 54 $step54 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test54-direct.csv") {
            foreach ($direct54 in @(Import-Csv -LiteralPath "$Output\test54-direct.csv")) {
                if ($direct54.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct54.Segment)    Verified direct skips sampled $($direct54.Verified)    Passed depth $($direct54.Visible)    Unmatched $($direct54.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct54.VerifiedPrior)    Verified this session    $($direct54.VerifiedOnline)    Rejected    $($direct54.Invalid)"
                    if ([int]$direct54.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct54.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '55') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated55=@{}
        foreach ($step55 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Targets55') {
            try {
                $args55=@{Output=$Output}
                if ($step55 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55') { $args55.Validated51=$validated55 }
                if ($step55 -eq 'Direct' -and $CacheRoot) { $args55.Cache=$CacheRoot }
                & "$repo\dev\test55\$step55.ps1" @args55
            }
            catch { Add-Content $status "Test 55 $step55 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test55-direct.csv") {
            foreach ($direct55 in @(Import-Csv -LiteralPath "$Output\test55-direct.csv")) {
                if ($direct55.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct55.Segment)    Verified direct skips sampled $($direct55.Verified)    Passed depth $($direct55.Visible)    Unmatched $($direct55.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct55.VerifiedPrior)    Verified this session    $($direct55.VerifiedOnline)    Rejected    $($direct55.Invalid)"
                    if ([int]$direct55.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct55.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '56') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated56=@{}
        foreach ($step56 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Targets55','Anchor56') {
            try {
                $args56=@{Output=$Output}
                if ($step56 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56') { $args56.Validated51=$validated56 }
                if ($step56 -eq 'Direct' -and $CacheRoot) { $args56.Cache=$CacheRoot }
                if ($step56 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Private GPU comparisons only. The original mesh expansion still runs.'
                }
                & "$repo\dev\test56\$step56.ps1" @args56
            }
            catch { Add-Content $status "Test 56 $step56 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test56-direct.csv") {
            foreach ($direct56 in @(Import-Csv -LiteralPath "$Output\test56-direct.csv")) {
                if ($direct56.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct56.Segment)    Verified direct skips sampled $($direct56.Verified)    Passed depth $($direct56.Visible)    Unmatched $($direct56.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct56.VerifiedPrior)    Verified this session    $($direct56.VerifiedOnline)    Rejected    $($direct56.Invalid)"
                    if ([int]$direct56.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct56.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '57') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated57=@{}
        # Use one validated set of anchor rows for both indirect reports.
        $indirect57=@{}
        foreach ($step57 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Targets55','Anchor56','Input57','Footprint57') {
            try {
                $args57=@{Output=$Output}
                if ($step57 -in 'Anchor56','Input57','Footprint57') { $args57.Validated57=$indirect57 }
                if ($step57 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56') { $args57.Validated51=$validated57 }
                if ($step57 -eq 'Direct' -and $CacheRoot) { $args57.Cache=$CacheRoot }
                if ($step57 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking saved mesh coverage and inputs privately. The original mesh expansion still runs.'
                }
                & "$repo\dev\test57\$step57.ps1" @args57
            }
            catch { Add-Content $status "Test 57 $step57 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test57-direct.csv") {
            foreach ($direct57 in @(Import-Csv -LiteralPath "$Output\test57-direct.csv")) {
                if ($direct57.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct57.Segment)    Verified direct skips sampled $($direct57.Verified)    Passed depth $($direct57.Visible)    Unmatched $($direct57.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct57.VerifiedPrior)    Verified this session    $($direct57.VerifiedOnline)    Rejected    $($direct57.Invalid)"
                    if ([int]$direct57.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct57.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '58') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated58=@{}
        # Use one validated set of anchor rows for the input, coverage and basis reports.
        $indirect58=@{}
        foreach ($step58 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Targets55','Anchor56','Input57','Footprint57','Basis58') {
            try {
                $args58=@{Output=$Output}
                if ($step58 -in 'Anchor56','Input57','Footprint57','Basis58') { $args58.Validated57=$indirect58 }
                if ($step58 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56') { $args58.Validated51=$validated58 }
                if ($step58 -eq 'Direct' -and $CacheRoot) { $args58.Cache=$CacheRoot }
                if ($step58 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking whether mesh orientation improves GPU predictions. The original draw stays active.'
                }
                & "$repo\dev\test58\$step58.ps1" @args58
            }
            catch { Add-Content $status "Test 58 $step58 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test58-direct.csv") {
            foreach ($direct58 in @(Import-Csv -LiteralPath "$Output\test58-direct.csv")) {
                if ($direct58.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct58.Segment)    Verified direct skips sampled $($direct58.Verified)    Passed depth $($direct58.Visible)    Unmatched $($direct58.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct58.VerifiedPrior)    Verified this session    $($direct58.VerifiedOnline)    Rejected    $($direct58.Invalid)"
                    if ([int]$direct58.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct58.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '59') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated59=@{}
        # Use one validated set of anchor rows for the input, coverage, basis and field reports.
        $indirect59=@{}
        foreach ($step59 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Targets55','Anchor56','Input57','Footprint57','Basis58','Fields59') {
            try {
                $args59=@{Output=$Output}
                if ($step59 -in 'Anchor56','Input57','Footprint57','Basis58','Fields59') { $args59.Validated57=$indirect59 }
                if ($step59 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56') { $args59.Validated51=$validated59 }
                if ($step59 -eq 'Direct' -and $CacheRoot) { $args59.Cache=$CacheRoot }
                if ($step59 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking pixel differences on indirect meshes. The original draw stays active.'
                }
                & "$repo\dev\test59\$step59.ps1" @args59
            }
            catch { Add-Content $status "Test 59 $step59 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test59-direct.csv") {
            foreach ($direct59 in @(Import-Csv -LiteralPath "$Output\test59-direct.csv")) {
                if ($direct59.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct59.Segment)    Verified direct skips sampled $($direct59.Verified)    Passed depth $($direct59.Visible)    Unmatched $($direct59.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct59.VerifiedPrior)    Verified this session    $($direct59.VerifiedOnline)    Rejected    $($direct59.Invalid)"
                    if ([int]$direct59.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct59.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '60') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated60=@{}
        # Use one validated set of anchor rows for the input, coverage, basis and field reports.
        $indirect60=@{}
        foreach ($step60 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Targets55','Anchor56','Input57','Footprint57','Basis58','Fields59') {
            try {
                $args60=@{Output=$Output}
                if ($step60 -in 'Anchor56','Input57','Footprint57','Basis58','Fields59') { $args60.Validated57=$indirect60 }
                if ($step60 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60') { $args60.Validated51=$validated60 }
                if ($step60 -eq 'Direct' -and $CacheRoot) { $args60.Cache=$CacheRoot }
                if ($step60 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking static geometry and road candidates. The original draw stays active.'
                }
                & "$repo\dev\test60\$step60.ps1" @args60
            }
            catch { Add-Content $status "Test 60 $step60 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test60-direct.csv") {
            foreach ($direct60 in @(Import-Csv -LiteralPath "$Output\test60-direct.csv")) {
                if ($direct60.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct60.Segment)    Verified direct skips sampled $($direct60.Verified)    Passed depth $($direct60.Visible)    Unmatched $($direct60.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct60.VerifiedPrior)    Verified this session    $($direct60.VerifiedOnline)    Rejected    $($direct60.Invalid)"
                    if ([int]$direct60.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct60.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '61') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated61=@{}
        # Use one validated set of anchor rows for the input, coverage, basis and field reports.
        $indirect61=@{}
        foreach ($step61 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Scene61','Targets55','Anchor56','Input57','Footprint57','Basis58','Fields59') {
            try {
                $args61=@{Output=$Output}
                if ($step61 -in 'Anchor56','Input57','Footprint57','Basis58','Fields59') { $args61.Validated57=$indirect61 }
                if ($step61 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Scene61') { $args61.Validated51=$validated61 }
                if ($step61 -eq 'Direct' -and $CacheRoot) { $args61.Cache=$CacheRoot }
                if ($step61 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking road and guardrail candidates. The original draw stays active.'
                }
                & "$repo\dev\test61\$step61.ps1" @args61
            }
            catch { Add-Content $status "Test 61 $step61 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test61-direct.csv") {
            foreach ($direct61 in @(Import-Csv -LiteralPath "$Output\test61-direct.csv")) {
                if ($direct61.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct61.Segment)    Verified direct skips sampled $($direct61.Verified)    Passed depth $($direct61.Visible)    Unmatched $($direct61.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct61.VerifiedPrior)    Verified this session    $($direct61.VerifiedOnline)    Rejected    $($direct61.Invalid)"
                    if ([int]$direct61.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct61.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '62') {
        # Stream50 runs Proof49 once and reuses its validated draw IDs and windows.
        $validated62=@{}
        # Use one validated set of anchor rows for the input, coverage, basis and field reports.
        $indirect62=@{}
        foreach ($step62 in 'Readiness','Direct','Transform','Coverage','Motion','Witness','Templates','Follow','Fit','Join','Roots','Pose48','Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Scene61','Targets55','Anchor56','Input57','Footprint57','Basis58','Fields59') {
            try {
                $args62=@{Output=$Output}
                if ($step62 -in 'Anchor56','Input57','Footprint57','Basis58','Fields59') { $args62.Validated57=$indirect62 }
                if ($step62 -in 'Stream50','Device51','Clipping51','Attrs51','Bias52','Surface52','Precision53','Native53','Layers54','Control55','Perspective56','Depth60','Scene61') { $args62.Validated51=$validated62 }
                if ($step62 -eq 'Direct' -and $CacheRoot) { $args62.Cache=$CacheRoot }
                if ($step62 -eq 'Anchor56' -and $flags -contains 'CaptureMode=Diagnostic') {
                    Write-Host 'Patrick Render    Checking road and guardrail candidates. The original draw stays active.'
                }
                & "$repo\dev\test62\$step62.ps1" @args62
            }
            catch { Add-Content $status "Test 62 $step62 report unavailable. $($_.Exception.Message)" }
        }
        if (Test-Path -LiteralPath "$Output\test62-direct.csv") {
            foreach ($direct62 in @(Import-Csv -LiteralPath "$Output\test62-direct.csv")) {
                if ($direct62.Verified -match '^\d+$') {
                    Write-Host "Patrick Render    $($direct62.Segment)    Verified direct skips sampled $($direct62.Verified)    Passed depth $($direct62.Visible)    Unmatched $($direct62.Unmatched)"
                    Write-Host "  Verified from a prior launch    $($direct62.VerifiedPrior)    Verified this session    $($direct62.VerifiedOnline)    Rejected    $($direct62.Invalid)"
                    if ([int]$direct62.Invalid -gt 0) { Write-Warning 'Direct geometry validation failed. Keep the ZIP and report any visual issues.' }
                } else { Write-Host "Patrick Render    Direct evidence $($direct62.ReceiptStatus)" }
            }
        }
    }
    if ($metadata.Generation -eq '40' -and $CacheRoot -and $flags -contains 'ProfileGpu=True') {
        foreach ($step40 in 'Roads','RoadBuild') {
            try { & "$repo\dev\test40\$step40.ps1" -Output $Output -Cache $CacheRoot }
            catch { Add-Content $status "$step40 analysis unavailable. $($_.Exception.Message)" }
        }
    }
    if ($metadata.Generation -eq '39' -and $CacheRoot -and $flags -contains 'ProfileGpu=True') {
        foreach ($step39 in 'Roads','RoadBuild') {
            try { & "$repo\dev\test39\$step39.ps1" -Output $Output -Cache $CacheRoot }
            catch { Add-Content $status "$step39 analysis unavailable. $($_.Exception.Message)" }
        }
    }
    if ($metadata.Generation -eq '38' -and $CacheRoot -and $flags -contains 'ProfileGpu=True') {
        foreach ($step38 in 'Roads','RoadBuild') {
            try { & "$repo\dev\test38\$step38.ps1" -Output $Output -Cache $CacheRoot }
            catch { Add-Content $status "$step38 analysis unavailable. $($_.Exception.Message)" }
        }
    }
    if ($metadata.Generation -eq '37' -and $CacheRoot -and $flags -contains 'ProfileGpu=True') {
        try { & "$repo\dev\test37\Roads.ps1" -Output $Output -Cache $CacheRoot }
        catch { Add-Content $status "Road candidate analysis unavailable. $($_.Exception.Message)" }
    }
    # Publish one complete archive, including both raw counters and segments.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $partial = "$Output.$([guid]::NewGuid().ToString('N')).partial"
    try {
        if ($PatrickReport17) {
            Write-Host 'Report    Compressing and checking files...'
            Compress-PatrickReport17 -Output $Output -Partial $partial
        } else {
            [IO.Compression.ZipFile]::CreateFromDirectory($Output,$partial)
            $archive = [IO.Compression.ZipFile]::OpenRead($partial)
            try {
                if ($archive.Entries.Count -ne @(Get-ChildItem $Output -File -Recurse -Force).Count) { throw 'Report archive incomplete' }
            } finally { $archive.Dispose() }
        }
        [IO.File]::Move($partial,"$Output.zip")
        if ($flags -match '^Generation=(?:1[3456789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$') {
            Set-Content -LiteralPath (Join-Path $session 'report-complete.txt') -Value 'Published' -Encoding ASCII -ErrorAction Continue
        }
    } finally {
        if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial }
    }
    Write-Host "Upload the finished ZIP at $Output.zip"
    if (Test-Path $status) { Get-Content $status | Write-Host }
    $gen = if ($flags -contains 'Generation=62') { 62 } elseif ($flags -contains 'Generation=61') { 61 } elseif ($flags -contains 'Generation=60') { 60 } elseif ($flags -contains 'Generation=59') { 59 } elseif ($flags -contains 'Generation=58') { 58 } elseif ($flags -contains 'Generation=57') { 57 } elseif ($flags -contains 'Generation=56') { 56 } elseif ($flags -contains 'Generation=55') { 55 } elseif ($flags -contains 'Generation=54') { 54 } elseif ($flags -contains 'Generation=53') { 53 } elseif ($flags -contains 'Generation=52') { 52 } elseif ($flags -contains 'Generation=51') { 51 } elseif ($flags -contains 'Generation=50') { 50 } elseif ($flags -contains 'Generation=49') { 49 } elseif ($flags -contains 'Generation=48') { 48 } elseif ($flags -contains 'Generation=47') { 47 } elseif ($flags -contains 'Generation=46') { 46 } elseif ($flags -contains 'Generation=45') { 45 } elseif ($flags -contains 'Generation=44') { 44 } elseif ($flags -contains 'Generation=43') { 43 } elseif ($flags -contains 'Generation=42') { 42 } elseif ($flags -contains 'Generation=41') { 41 } elseif ($flags -contains 'Generation=40') { 40 } elseif ($flags -contains 'Generation=39') { 39 } elseif ($flags -contains 'Generation=38') { 38 } elseif ($flags -contains 'Generation=37') { 37 } elseif ($flags -contains 'Generation=36') { 36 } elseif ($flags -contains 'Generation=35') { 35 } elseif ($flags -contains 'Generation=34') { 34 } elseif ($flags -contains 'Generation=33') { 33 } elseif ($flags -contains 'Generation=32') { 32 } elseif ($flags -contains 'Generation=31') { 31 } elseif ($flags -contains 'Generation=30') { 30 } elseif ($flags -contains 'Generation=29') { 29 } elseif ($flags -contains 'Generation=28') { 28 } elseif ($flags -contains 'Generation=27') { 27 } elseif ($flags -contains 'Generation=26') { 26 } elseif ($flags -contains 'Generation=25') { 25 } elseif ($flags -contains 'Generation=24') { 24 } elseif ($flags -contains 'Generation=23') { 23 } elseif ($flags -contains 'Generation=22') { 22 } elseif ($flags -contains 'Generation=21') { 21 } elseif ($flags -contains 'Generation=20') { 20 } elseif ($flags -contains 'Generation=19') { 19 } elseif ($flags -contains 'Generation=18') { 18 } elseif ($flags -contains 'Generation=17') { 17 } elseif ($flags -contains 'Generation=16') { 16 } elseif ($flags -contains 'Generation=15') { 15 } elseif ($flags -contains 'Generation=14') { 14 } else { 13 }
    if ($gen -ge 21 -and (Test-Path "$Output\test$gen-capture.csv")) {
        foreach ($c in (Import-Csv "$Output\test$gen-capture.csv")) {
            Write-Host "Recording    $($c.Segment)    $($c.Status)    $($c.PresentSpanSeconds) seconds"
        }
    }
    if ($gen -ge 20 -and (Test-Path "$Output\test$gen-draws.csv")) {
        foreach ($draw in (Import-Csv "$Output\test$gen-draws.csv")) {
            Write-Host "Patrick Assets    $($draw.Segment)    $($draw.Status)" -ForegroundColor Cyan
            if ($draw.RecordedCommands) {
                $label=if ($gen -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { 'Generated shader layouts on' } else { 'Generated assets on' }
                Write-Host "  $label $($draw.WithGenerated) of $($draw.RecordedCommands) mesh commands ($($draw.WithGeneratedPct)%)    Paired $($draw.Paired)"
            }
        }
    }
    if ($gen -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and (Test-Path "$Output\test$gen-render.csv")) {
        foreach ($r in (Import-Csv "$Output\test$gen-render.csv")) {
            Write-Host "Patrick Render    $($r.Segment)    $($r.Status)" -ForegroundColor Cyan
            if ($gen -in 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $r.ResidentIndexPages -match '^\d+$') {
                Write-Host "  Resident index pages    $($r.ResidentIndexPages)    Archive records    $($r.ArchiveRows)"
            }
            if ($r.SampledLocalIndexCommands -match '^\d+$') {
                Write-Host "  Verified local index commands in GPU samples    $($r.SampledLocalIndexCommands)"
            }
            $archiveCount=if ($gen -ge 27) { $r.ArchivedFullMeshDispatches } else { $r.FullMeshDispatchesBypassed }
            if ($archiveCount -match '^\d+$') {
                $label=if ($gen -in 44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { 'Direct cache selections (see receipts for verified draws)' }
                    elseif ($gen -in 41,42,43) { "Legacy direct skips (see the Test $gen gate report for indirect skips)" }
                    elseif ($gen -eq 40) { 'Legacy direct skips (see the Test 40 gate report for indirect skips)' }
                    elseif ($gen -eq 39) { 'Legacy direct skips (see the Test 39 gate report for indirect skips)' }
                    elseif ($gen -eq 38) { 'Legacy direct skips (see the Test 38 gate report for indirect skips)' }
                    elseif ($gen -eq 37) { 'Mesh dispatches skipped before expansion (stored draws are counted separately)' }
                    elseif ($gen -in 26,27,28,29,30,31,32,33,34,35,36) { 'Full dispatches replaced by archived vertex and index buffers' }
                    else { 'Complete mesh dispatches bypassed' }
                Write-Host "  $label    $archiveCount"
            }
            if ([long]$r.SampledBindingErrors -or [long]$r.SampledWidthErrors) {
                Write-Warning 'GPU validation error. Keep this report and stop performance comparisons.'
            }
        }
    }
    if ($gen -ge 17 -and $gen -notin 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and (Test-Path "$Output\test$gen-topology.csv")) {
        foreach ($sample in (Import-Csv "$Output\test$gen-topology.csv" | Where-Object Segment -like 'Manual*')) {
            if ($sample.LiveReusePct -ne '') {
                Write-Host "Triangle reuse    $($sample.LiveMatches) of $($sample.LiveBlocks) sampled live blocks    $($sample.LiveReusePct)%"
            } elseif ([long]$sample.DirectDraws -gt 0 -and $flags -contains 'TopologyRequested=True') {
                if ($gen -ge 21) { Write-Host 'Triangle reuse active. Option 3 runs the baseline without it.' }
                else { Write-Host 'Triangle reuse active. Option 7 repeats Clean with just this feature disabled.' }
            }
        }
    }
    if ($flags -match '^Generation=(?:1[3456789]|20|21|22|23|24|25|26|27|28|29|30|31|32|33|34|35|36|37|38|39|40|41|42|43|44|45|46|47|48|49|50|51|52|53|54|55|56|57|58|59|60|61|62)$' -and (Test-Path "$Output\test$gen-summary.csv")) {
        if ($gen -in 16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and (Test-Path "$Output\test$gen-assets.csv")) {
            $assets=Import-Csv "$Output\test$gen-assets.csv" | Select-Object -First 1
            Write-Host "Compact pipelines $($assets.CompactPipelines)    Pruned writes $($assets.StorePipelines)    Standard shaders $($assets.StandardReady)    Indexed shaders $($assets.IndexedReady)"
            if ($assets.Mode -eq 'Clean' -and $assets.LayoutsEnabled -eq 'True' -and [long]$assets.AcceptedPipelines -gt 0) {
                if ($gen -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
                    if ($gen -in 57,58,59,60,61,62) { Write-Host 'Both modes keep the original indirect draws. Diagnostic includes extra measurements.' }
                    elseif ($gen -in 43,44,45,46,47,48,49,50,51,52,53,54,55,56) { Write-Host 'Diagnostic and Clean both enable replay. Their timing difference includes diagnostic overhead.' }
                    elseif ($gen -in 41,42) { Write-Host 'Both clean drives keep identical compute. Check stored skips before interpreting timing.' }
                    elseif ($gen -eq 40) { Write-Host 'Both clean drives use the same rendering. Verify live compute shader changes before interpreting the difference.' }
                    elseif ($gen -eq 39) { Write-Host 'Both clean drives use the same rendering. Verify live compute shader changes before interpreting the difference.' }
                    elseif ($gen -eq 38) { Write-Host 'Both clean drives share the compute settings. Check measured skip counts before attributing a difference.' }
                    elseif ($gen -eq 37) { Write-Host 'Both clean drives share compute. Check stored geometry activity before comparing frame times.' }
                    elseif ($gen -eq 36) { Write-Host 'Full-rate rendering. Compare clean option 3 and option 4 on the same route.' }
                    elseif ($gen -eq 35) { Write-Host 'Check test35-speed.csv for separate phase times. Clean drives are optional.' }
                    elseif ($gen -eq 34) { Write-Host 'Options 3 and 4 share compute and local geometry. Only the direct routes change.' }
                    elseif ($gen -in 32,33) { Write-Host 'Compare options 3 and 4 on the same route. Only the three compute programs change.' }
                    elseif ($gen -eq 31) { Write-Host 'Compare options 3 and 4 on the same route. Only direct vertex draws change.' }
                    elseif ($flags -contains 'LocalReuseRequested=True') { Write-Host 'Use 4 to repeat this route with local geometry off and the same generated layouts.' }
                    else { Write-Host 'Use 3 to repeat this route with local geometry on and the same generated layouts.' }
                } else {
                    $compare = if ($gen -ge 17) { 6 } else { 8 }
                    Write-Host "Optional comparison available. Use $compare for the same drive with generated assets disabled."
                }
            }
        }
        foreach ($row in (Import-Csv "$Output\test$gen-summary.csv")) {
            if ($gen -ge 21 -and $row.BenchmarkEligible -ne 'True') {
                Write-Host "$($row.Segment)    Unscored    $($row.CaptureStatus)    See the ZIP for observations." -ForegroundColor Yellow
                continue
            }
            Write-Host "$($row.Mode) $($row.Segment)    $($row.AverageFPS) FPS    Mean $($row.MeanFrameMs) ms    P99 $($row.P99ms) ms    Peak $($row.PeakFrameMs) ms"
            Write-Host "At least 80 ms = $($row.AtLeast80ms)    At least 100 ms = $($row.AtLeast100ms)    $($row.Status)"
            if ($gen -in 16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and (Test-Path "$Output\test$gen-deadlines.csv")) {
                $budget=Import-Csv "$Output\test$gen-deadlines.csv" | Where-Object { $_.Segment -eq $row.Segment -and $_.TargetFPS -eq '60' } | Select-Object -First 1
                if ($budget) {
                    $tail=[math]::Round([double]$budget.P999Ms,3)
                    Write-Host "60 FPS budget (16.67 ms)    P99.9 $tail ms    Late $($budget.Missed)/$($budget.Intervals)    Clean timing eligible $($budget.CleanTimingEligible)"
                }
            }
        }
    }
}
