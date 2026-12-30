param([ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=17)
# Exercise the menu action against synthetic runs without touching a real Desktop or runtime.
$ErrorActionPreference = 'Stop'
$original = $env:LOCALAPPDATA
$root = Join-Path $env:TEMP ('Patrick Recovery ' + [guid]::NewGuid().ToString('N'))
$destination = Join-Path $root 'Desktop'
$runs = Join-Path $root "Patrick\Prerelease-1.0.2\Test$Generation\Runs"
$recover = Join-Path $PSScriptRoot "..\test$Generation\Recover.ps1"
try {
    $env:LOCALAPPDATA = $root
    [void][IO.Directory]::CreateDirectory($destination)
    $older,$interrupted,$published,$moved,$wrong,$empty = @(1..6 | ForEach-Object { "20261224-03000$_-123-aaaaaa" })
    foreach ($stamp in $older,$interrupted,$published,$moved,$wrong,$empty) {
        $run = Join-Path $runs $stamp
        [void][IO.Directory]::CreateDirectory("$run\Runtime\logs")
        [void][IO.Directory]::CreateDirectory("$run\Capture")
        @("Generation=$Generation",'Trial=PatrickUnified','ProfileGpu=False','Rgp=False') | Set-Content "$run\Runtime\active-profile.txt"
        if ($stamp -ne $empty) { @('utc_ms,frame_us','12,123','13,') | Set-Content "$run\Runtime\logs\native.csv" }
    }
    @('Generation=12','Trial=PatrickUnified') | Set-Content "$runs\$wrong\Runtime\active-profile.txt"
    Set-Content "$runs\$moved\Capture\report-complete.txt" 'Published'
    $existing = "$destination\Patrick 1.0.2 T$Generation - PatrickUnified - Driving - Clean - $published.zip"
    Set-Content $existing 'keep'
    $run = Join-Path $runs $interrupted
    $session = Join-Path $run 'Capture'
    if ($Generation -ge 36) {
        $public36='patrick-kernel36.txt','patrick-dispatch36.txt','patrick-proof36.txt'
        foreach ($name in $public36) { Set-Content "$run\Runtime\logs\$name" 'sample' }
        Set-Content "$run\Runtime\logs\patrick-proof36.bin" 'private'
    }
    if ($Generation -ge 41) {
        $public41='patrick-rotation41.txt','patrick-static41.txt','patrick-witness41.txt','patrick-source41.txt'
        foreach ($name in $public41) { Set-Content "$run\Runtime\logs\$name" 'sample' }
        Set-Content "$run\Runtime\logs\patrick-static41.bin" 'private'
    }
    if ($Generation -ge 42) {
        $public42='patrick-pages42.txt','patrick-lineage42.txt','patrick-visibility42.txt','patrick-test42-profile-20261229-043812-100.txt'
        if ($Generation -eq 43) { $public42+='patrick-device43.txt','patrick-test43-profile-20261229-043812-100.txt' }
        if ($Generation -eq 44) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test44-profile-20261229-043812-100.txt' }
        if ($Generation -eq 45) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test45-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt' }
        if ($Generation -eq 46) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test46-profile-20261229-044812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt' }
        if ($Generation -eq 47) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test47-profile-20261229-045812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt' }
        if ($Generation -eq 48) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test48-profile-20261229-060812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt' }
        if ($Generation -eq 49) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test49-profile-20261229-071248-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt' }
        if ($Generation -eq 50) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test50-profile-20261229-075812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt' }
        if ($Generation -eq 62) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test62-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt','patrick-depth60.txt','patrick-scene61.txt' }
        if ($Generation -eq 61) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test61-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt','patrick-depth60.txt','patrick-scene61.txt' }
        if ($Generation -eq 60) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test60-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt','patrick-depth60.txt' }
        if ($Generation -eq 59) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test59-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt','patrick-fields59.txt' }
        if ($Generation -eq 58) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test58-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt','patrick-basis58.txt' }
        if ($Generation -eq 57) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test57-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt','patrick-footprint57.txt','patrick-input57.txt' }
        if ($Generation -eq 56) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test56-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt','patrick-perspective56.txt','patrick-anchor56.txt' }
        if ($Generation -eq 55) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test55-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt','patrick-control55.txt','patrick-indirect55.txt' }
        if ($Generation -eq 54) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test54-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt','patrick-layers54.txt' }
        if ($Generation -eq 53) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test53-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt','patrick-precision53.txt','patrick-native53.txt' }
        if ($Generation -eq 52) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test52-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt','patrick-queue52.txt','patrick-bias52.txt','patrick-raster52.txt','patrick-surface52.txt' }
        if ($Generation -eq 51) { $public42+='patrick-device43.txt','patrick-transform44.txt','patrick-direct44.txt','patrick-test51-profile-20261229-043812-100.txt','patrick-events45.txt','patrick-motion45.txt','patrick-coverage45.txt','patrick-witness45.txt','patrick-templates46.txt','patrick-dispatch46.txt','patrick-follow46.txt','patrick-uses47.txt','patrick-fit47.txt','patrick-join47.txt','patrick-roots47.txt','patrick-pose48.txt','patrick-pose48-stats.txt','patrick-compute48.txt','patrick-proof49.txt','patrick-compute49.txt','patrick-stream50.txt','patrick-compute50.txt','patrick-device51.txt','patrick-path51.txt','patrick-clip51.txt','patrick-attrs51.txt','patrick-compute51.txt' }
        $private42='patrick-pages42.bin','pc-surface38.local','patrick-private42.txt'
        if ($Generation -in 61,62) { $private42+='patrick-scene61-private.txt','patrick-scene61.bin','pc-scene61.local' }
        if ($Generation -in 60,61,62) { $private42+='patrick-depth60-private.txt','patrick-depth60.bin','pc-depth60.local' }
        if ($Generation -in 59,60,61,62) { $private42+='patrick-fields59-private.txt','patrick-fields59.bin','pc-fields59.local' }
        if ($Generation -in 58,59,60,61,62) { $private42+='patrick-basis58-private.txt','patrick-basis58.bin','pc-basis58.local' }
        if ($Generation -in 57,58,59,60,61,62) { $private42+='patrick-footprint57-private.txt','patrick-footprint57.bin','pc-footprint57.local','patrick-input57-private.txt','patrick-input57.bin','pc-input57.local' }
        if ($Generation -in 56,57,58,59,60,61,62) { $private42+='patrick-perspective56-private.txt','patrick-perspective56.bin','pc-perspective56.local','patrick-anchor56-private.txt','patrick-anchor56.bin','pc-anchor56.local' }
        if ($Generation -in 55,56,57,58,59,60,61,62) { $private42+='patrick-control55-private.txt','patrick-control55.bin','pc-control55.local','patrick-indirect55-private.txt','patrick-indirect55.bin','pc-indirect55.local' }
        if ($Generation -in 54,55,56,57,58,59,60,61,62) { $private42+='patrick-layers54-private.txt','patrick-layers54.bin','pc-layers54.local' }
        if ($Generation -in 53,54,55,56,57,58,59,60,61,62) { $private42+='patrick-native53-private.txt','patrick-precision53.bin','pc-native53.local' }
        if ($Generation -in 52,53,54,55,56,57,58,59,60,61,62) { $private42+='patrick-surface52-private.txt','patrick-bias52.bin','patrick-raster52.bin','pc-static52.local' }
        if ($Generation -in 50,51,52,53,54,55,56,57,58,59,60,61,62) { $private42+='pc-stream50.local','patrick-stream50.bin','patrick-stream50-private.txt' }
        if ($Generation -in 49,50,51,52,53,54,55,56,57,58,59,60,61,62) { $private42+='pc-matrix49.local','patrick-matrix49.bin','patrick-matrix49-private.txt' }
        if ($Generation -in 48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
            $private42+='pc-pose48.local','pc-root47.local','pc-templates46.local','patrick-pose48.bin','patrick-pose48-private.txt'
        }
        foreach ($name in $public42) { Set-Content "$run\Runtime\logs\$name" 'sample' }
        foreach ($name in $private42) { Set-Content "$run\Runtime\logs\$name" 'private' }
    }
    if ($Generation -ge 23) {
        Set-Content "$run\Runtime\logs\patrick-tiles23.txt" 'test'
        if ($Generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
            if ($Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
                if ($Generation -in 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
                    if ($Generation -ge 27) {
                        Set-Content "$run\Runtime\logs\patrick-input27.txt" 'input'
                        Set-Content "$run\Runtime\logs\patrick-indirect27.txt" 'dispatch'
                        Set-Content "$run\Runtime\logs\patrick-compute27.txt" 'compute'
                        Set-Content "$run\Runtime\logs\patrick-input27.bin" 'private'
                        Set-Content "$run\Runtime\logs\patrick-discovery27.index" 'private'
                        Set-Content "$run\Runtime\logs\patrick-other27.txt" 'private'
                    }
                    Set-Content "$run\Runtime\logs\patrick-probe26.txt" 'probe'
                    Set-Content "$run\Runtime\logs\patrick-geometry26.txt" 'geometry'
                    Set-Content "$run\Runtime\logs\patrick-ranks25.csv" 'exclude'
                }
                Set-Content "$run\Runtime\logs\patrick-inputs25.txt" 'inputs'
                Set-Content "$run\Runtime\logs\patrick-render25.txt" 'render'
                Set-Content "$run\Runtime\logs\pc-index25.txt" 'exclude'
                Set-Content "$run\Runtime\logs\pc-index25.bin" 'exclude'
                Set-Content "$run\Runtime\logs\patrick-discovery25.index" 'exclude'
            }
            Set-Content "$run\Runtime\logs\patrick-static24.txt" 'counts'
            Set-Content "$run\Runtime\logs\active24.bin" 'exclude'
            Set-Content "$run\Runtime\logs\study-100-101.bin" 'exclude'
        }
        Set-Content "$run\Runtime\logs\patrick-patterns23.bin" 'private'
    }
    [void][IO.Directory]::CreateDirectory("$run\UserData")
    Set-Content "$run\UserData\save.bin" 'keep'
    Set-Content "$session\unrelated.csv" 'keep'
    Set-Content "$run\Runtime\logs\other.log" 'keep'
    Set-Content "$run\Runtime\patrick-assets16.csv" 'mesh,pixel,variant,kind,status'
    Set-Content "$run\Runtime\logs\native.assets.csv" 'mesh,pixel,variant,kind,status'
    Set-Content "$run\Runtime\logs\shader.bin" 'keep'
    @('QPC,Frequency,UTC','1000,1000,2026-12-24T03:00:00Z') | Set-Content "$session\opening-anchor.csv"
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
        'Start,Manual01,1000,1000,180,2026-12-24T03:00:00Z',
        'Cancel,Manual01,1000,1000,180,2026-12-24T03:00:00Z',
        'Start,Manual02,2000,1000,180,2026-12-24T03:00:01Z') | Set-Content "$session\markers.csv"
    @('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents',
        'vodka.exe,12,A,1000,100','vodka.exe,12,A,2000,100','vodka.exe,12,A,4000,100',
        'vodka.exe,12,B,999999,100','other.exe,13,A,888888,100','vodka.exe,12,A,') | Set-Content "$session\continuous.csv"
    $hash = (Get-FileHash "$session\continuous.csv").Hash

    # A busy file must not be skipped or published as a successful recovery.
    $busy = [IO.File]::Open("$run\Runtime\logs\native.csv",[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    $blocked = $false
    try { & $recover -Desktop $destination } catch { $blocked = $true } finally { $busy.Dispose() }
    if (!$blocked -or (Test-Path "$session\recovery-saved.txt") -or @(Get-ChildItem $destination -Force).Count -ne 1) {
        throw 'Locked recording published or left a partial file.'
    }
    & $recover -Desktop $destination
    $path = "$destination\Patrick 1.0.2 T$Generation - RECOVERED INCOMPLETE - Clean - $interrupted.zip"
    if (!(Test-Path $path) -or @(Get-ChildItem $destination -File).Count -ne 2) { throw 'Wrong recovery selection.' }
    $zip = [IO.Compression.ZipFile]::OpenRead($path)
    try {
        $names = @($zip.Entries | Select-Object -ExpandProperty FullName)
        $expected=8
        if ($Generation -ge 23) {
            $expected=if ($Generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { 10 } else { 9 }
            if ($Generation -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
                $expected+=2
                if ($Generation -in 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
                    $expected+=2
                    if ($Generation -ge 27) {
                        $expected+=3
                        if ($names -notcontains 'patrick-input27.txt' -or $names -notcontains 'patrick-indirect27.txt' -or
                            $names -notcontains 'patrick-compute27.txt' -or $names -contains 'patrick-input27.bin' -or
                            $names -contains 'patrick-other27.txt' -or $names -contains 'patrick-discovery27.index') {
                            throw 'Test 27 recovery must isolate private input records.'
                        }
                    }
                    if ($names -notcontains 'patrick-probe26.txt' -or $names -notcontains 'patrick-geometry26.txt' -or
                        $names -contains 'patrick-ranks25.csv') { throw 'Test 26 recovery must include public diagnostics only.' }
                }
                if ($names -notcontains 'patrick-render25.txt' -or $names -notcontains 'patrick-inputs25.txt' -or $names -contains 'pc-index25.txt' -or $names -contains 'pc-index25.bin' -or $names -contains 'patrick-discovery25.index') {
                    throw 'Test 25 recovery must isolate private fingerprints.'
                }
            }
            if ($Generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and ($names -notcontains 'patrick-static24.txt' -or $names -contains 'active24.bin' -or $names -contains 'study-100-101.bin')) { throw 'Test 24 recovery selection' }
            if ($names -notcontains 'patrick-tiles23.txt'  -or $names -contains 'patrick-patterns23.bin') { throw 'Incorrect geometry recovery selection' }
        }
        if ($Generation -ge 36) {
            $expected+=$public36.Count
            foreach ($name in $public36) { if ($names -notcontains $name) { throw "Missing recovered $name" } }
            if ($names -contains 'patrick-proof36.bin') { throw 'Unexpected recovery of private buffer.' }
        }
        if ($Generation -ge 41) {
            $expected+=$public41.Count
            foreach ($name in $public41) { if ($names -notcontains $name) { throw "Missing recovered $name" } }
            if ($names -contains 'patrick-static41.bin') { throw 'Unexpected recovery of local geometry.' }
        }
        if ($Generation -ge 42) {
            $expected+=$public42.Count
            foreach ($name in $public42) { if ($names -notcontains $name) { throw "Missing recovered $name" } }
            foreach ($name in $private42) { if ($names -contains $name) { throw "Private file in recovery ZIP $name" } }
        }
        if ($names.Count -ne $expected -or $names -notcontains 'native.assets.csv' -or
            $names -notcontains 'patrick-assets16.csv' -or $names -contains 'shader.bin' -or $names -notcontains 'native.csv' -or $names -notcontains 'continuous.csv' -or
            $names -match 'other\.log|unrelated|save\.bin|summary') { throw 'Recovery copied unrelated files or scored partial data.' }
        $reader = [IO.StreamReader]::new($zip.GetEntry('status.txt').Open())
        try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
        if ($text -notmatch 'INCOMPLETE' -or $text -notmatch 'exit unconfirmed' -or $text -notmatch 'session span 3 s' -or
            $text -notmatch 'Manual01 cancelled' -or $text -notmatch 'Manual02 start only. Observed span 2 s') {
            throw "Incorrect interruption status. $text"
        }
    } finally { $zip.Dispose() }
    if ((Get-FileHash "$session\continuous.csv").Hash -ne $hash -or (Get-Content $existing) -ne 'keep') {
        throw 'Recovery changed source data or an existing report.'
    }
    Remove-Item -LiteralPath $path
    & $recover -Desktop $destination
    & $recover -Desktop $destination
    if ((Test-Path $path) -or !(Test-Path "$destination\*RECOVERED*$older.zip") -or @(Get-ChildItem $destination -File).Count -ne 2) {
        throw 'Moved or published runs must be skipped. Native-only data should be recoverable.'
    }
    @("Generation=$Generation",'Trial=PatrickUnified','ProfileGpu=True','Rgp=True') | Set-Content "$runs\$empty\Runtime\active-profile.txt"
    Set-Content "$runs\$empty\Capture\Patrick.rgp" 'fixture'
    & $recover -Desktop $destination
    $zip = [IO.Compression.ZipFile]::OpenRead("$destination\Patrick 1.0.2 T$Generation - RECOVERED INCOMPLETE - AMD Profile - $empty.zip")
    try {
        if (!$zip.GetEntry("Patrick T$Generation - AMD Profile.rgp")) { throw 'Interrupted AMD trace missing.' }
    } finally { $zip.Dispose() }
    Write-Host "Test $Generation interrupted recording recovery passed."
} finally {
    $env:LOCALAPPDATA = $original
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
