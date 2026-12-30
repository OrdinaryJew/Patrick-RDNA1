# Exercise the actual disk inventory and receipt path with a synthetic driver
# and one synthetic preload. The native renderer remains the payload authority.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Shared.ps1"
. "$PSScriptRoot\..\launcher\Prepare-Shaders.ps1"
$navi = Get-Content "$PSScriptRoot\..\engine\navi.json" -Raw | ConvertFrom-Json
$build = @{commit=('a'*40);navi=$navi.commit}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('p'+[guid]::NewGuid().ToString('N').Substring(0,8))
$script:driver = 'Fixture/driver-A'
$script:starts = 0
function Get-PatrickDisplayIdentity { $script:driver }
function Invoke-PatrickPreload($StartInfo,$RunDirectory) {
    $script:starts++
    $log = "$RunDirectory\preload-err.log"
    [IO.File]::WriteAllText($log,$script:fixture)
    $report = Get-PatrickPreloadEvidence $log $StartInfo.EnvironmentVariables['LARP_CACHE_DIR'] 0
    Write-PatrickState "$RunDirectory\preload-summary.json" $report
    return $report
}
function Check-Receipt([string]$Id,[string]$Expected,[bool]$Allow=$true,[string]$Scale='Native') {
    $run = New-PatrickFolder "$temp\$Id"
    $before = $script:starts
    $test = Invoke-PatrickEnsurePreload -StartInfo $info -RunDirectory $run -Shared $shared -Build $build -Scale $Scale -Verbose
    $summary = [IO.File]::ReadAllText("$run\preload-summary.json") | ConvertFrom-Json
    $runs = if ($Expected -eq 'Ready') { 0 } else { 1 }
    if ($script:starts -ne ($before+$runs) -or $test.Status -cne $Expected -or
        $summary.Status -cne $Expected -or $test.CanPlay -ne $Allow) {
        throw ("Wrong preload result for $Id " + ($test | ConvertTo-Json -Compress))
    }
}

$shared = $null
try {
    $data = New-PatrickFolder "$temp\data\7952987A"
    $ini = "$data\settings.ini"
    [IO.File]::WriteAllText($ini,'upscaler_mode = native')
    [IO.File]::WriteAllText("$temp\game_scarlett_master.exe",'fixture')
    $info = [Diagnostics.ProcessStartInfo]::new('fixture.exe','run --execute --console series-s')
    $info.UseShellExecute = $false
    $v = $info.EnvironmentVariables
    $v.Clear()
    $v['LARP_DATA_DIR'] = "$temp\data"
    $v['LARP_GAME_DIR'] = $temp
    $v['LARP_PIPELINE_NO_HOLD'] = '0'
    $paths = @()
    foreach ($preset in 'stock_x','stock_s','rdna1') {
        $shared = Open-PatrickSharedCache "$temp\1.0.2\Release-rdna1" $navi $preset
        $paths += $shared.Runtime
        $v['LARP_CACHE_DIR'] = $shared.Runtime
        $child = New-PatrickPreloadStartInfo $info "$temp\$preset"
        if ($child.EnvironmentVariables['LARP_CACHE_DIR'] -ne $shared.Runtime -or
            $shared.Preset -ne $preset -or (($preset -eq 'stock_x') -ne ($shared.Console -eq 'series-x'))) {
            throw 'Wrong graphics cache namespace.'
        }
        $shared.Lease.Dispose()
    }
    if (@($paths | Sort-Object -Unique).Count -ne 3) { throw 'Graphics presets share a cache.' }

    # Keep the longest fixture names below legacy Windows PowerShell MAX_PATH.
    $shared = Open-PatrickSharedCache "$temp\Release-rdna1" $navi rdna1
    $v['LARP_CACHE_DIR'] = $shared.Runtime
    $dir = New-PatrickFolder "$($shared.Runtime)\pipelines"
    $catalog = "$dir\created-pipelines.bin"
    $tag = [Text.Encoding]::ASCII.GetBytes('VICPSOS1')
    $record = [BitConverter]::GetBytes([int]1) + [byte]22
    [IO.File]::WriteAllBytes($catalog, [byte[]]($tag + $record))
    [IO.File]::WriteAllBytes("$dir\created-shaders.bin", [byte[]]([Text.Encoding]::ASCII.GetBytes('VICPSHD1') + $record))
    $scope = 'blobs-windows-v1-' + ('a'*64) + '-' + ('b'*16) + '-plain'
    $blobDir = New-PatrickFolder "$dir\$scope\01"
    $shaderDir = New-PatrickFolder "$($shared.Runtime)\shaders\ef"
    $blobPath = Join-Path $blobDir ('01'*15)
    $shaderPath = Join-Path $shaderDir ('ef'*31)
    $manifest = "$dir\$scope\warm-manifest-v2.bin"
    # Two title keys sharing one host blob is valid.
    $entry = [byte[]]((@(2)*16) + (@(1)*16) + (@(3)*16))
    $bytes = [byte[]]([Text.Encoding]::ASCII.GetBytes('VICMAN02') + (@(0)*32) + $entry + $entry)
    $bytes[88] = 3
    [IO.File]::WriteAllBytes($manifest,$bytes)
    [IO.File]::WriteAllBytes($blobPath,[byte[]](@(1)*36))
    [IO.File]::WriteAllBytes($shaderPath,[byte[]](@(1)*12))
    $good = @"
INFO pipeline blobs: scoped entries folder=$dir\$scope
INFO pipelines: those of the title's creations in earlier runs are queued listed=1 queued=1 without_a_stored_shader=0
INFO pipeline: left out pipeline=dummy reason="AMD amdxc64 breakable-glass prepass crash workaround (LARP_AMD_GLASS_PREPASS=1 keeps it)"
INFO pipelines: every queued one is made made=2 loaded_with_blob=1 skipped_with_blob=0 created_without_blob=0 manifest_skipped=0 shader_cache_hits=1 shader_cache_misses=0
INFO pipelines: preload done, leaving made=2 input_held=1 pending_pipelines=0 blobs_not_written=0 blobs_written=0 write_failed=0 no_blob_from_host=0 host_failures=0 stable=true
"@
    $script:fixture = $good
    Check-Receipt first Observed
    Check-Receipt warm Ready
    if ((Get-PatrickWarmReceipt $shared $build Native).Result.DriverExclusions -ne 1) { throw 'Driver exclusion lost.' }
    if ((Get-PatrickWarmReceipt $shared $build Native).Result.QuadFallbacks -ne 0) { throw 'Missing optional count did not default to zero.' }
    $damaged = Get-PatrickWarmReceipt $shared $build Native
    $damaged.Result.PendingPipelines = 1
    Write-PatrickState "$($shared.Base)\preload-Native.json" $damaged
    Check-Receipt damagedReceipt Observed
    Check-Receipt scale Observed $true Quality
    $script:driver = 'Fixture/driver-B'
    Check-Receipt driver Observed
    [IO.File]::WriteAllText($ini,'upscaler_mode = quality')
    Check-Receipt settings Observed
    [IO.File]::WriteAllBytes($catalog,[byte[]]($tag+$record+$record))
    Check-Receipt growth Observed
    [IO.File]::WriteAllBytes($catalog,[byte[]]($tag+$record+[BitConverter]::GetBytes([int]1)+[byte]23))
    Check-Receipt changed Observed
    [IO.File]::WriteAllText("$dir\quad-pipelines.txt",'variant')
    Check-Receipt variant Observed
    [IO.File]::Delete($blobPath)
    Check-Receipt missing Incomplete
    [IO.File]::WriteAllBytes($blobPath,[byte[]](@(1)*36))
    Check-Receipt repair Observed
    [IO.File]::Delete($shaderPath)
    Check-Receipt missingShader Incomplete
    [IO.File]::WriteAllBytes($shaderPath,[byte[]](@(1)*12))
    Check-Receipt repairedShader Observed
    [IO.File]::AppendAllText($manifest,'x')
    Check-Receipt torn Incomplete
    [IO.File]::WriteAllBytes($manifest,$bytes)
    Check-Receipt recovered Observed
    [IO.File]::WriteAllText("$($shared.Base)\preload-Native.json",'{')
    Check-Receipt corruptedReceipt Observed
    Save-PatrickWarmReceipt $shared $build Native @{Status='Running'}
    $script:fixture = $good.Replace('host_failures=0','host_failures=1')
    Check-Receipt host Incomplete $false
    $script:fixture = $good.Replace('stable=true','stable=false')
    Check-Receipt unstable Incomplete $false
    $script:fixture = $good.Replace('manifest_skipped=0','manifest_skipped=1')
    Check-Receipt skipped Incomplete $false
    $script:fixture = $good.Replace('no_blob_from_host=0','no_blob_from_host=1')
    Check-Receipt nonpersistent Incomplete
    # Test 64 requested six optional variants with no usable pixel stage.
    # One required pipeline was built and saved. Only this work counts.
    $quad = @"
INFO pipeline blobs: scoped entries folder=$dir\$scope
INFO pipelines: those of the title's creations in earlier runs are queued listed=1 queued=1 without_a_stored_shader=0
INFO pipelines: every queued one is made made=7 loaded_with_blob=0 skipped_with_blob=0 created_without_blob=1 manifest_skipped=0 shader_cache_hits=0 shader_cache_misses=1
INFO pipelines: preload done, leaving made=7 input_held=1 pending_pipelines=0 blobs_not_written=0 blobs_written=1 write_failed=0 no_blob_from_host=0 host_failures=0 quad_fallbacks=6 stable=true
"@
    $script:fixture = $quad
    Check-Receipt quad Observed
    Check-Receipt quadWarm Ready
    $receipt = Get-PatrickWarmReceipt $shared $build Native
    $result = $receipt.Result
    if ($result.QuadFallbacks -ne 6 -or $result.Made -ne 7 -or $result.Drained -ne 7 -or
        $result.CreatedWithoutBlob -ne 1 -or $result.HostFailures -ne 0) { throw 'Incorrect quad fallback evidence.' }
    $receipt.Result.QuadFallbacks = 7
    Write-PatrickState "$($shared.Base)\preload-Native.json" $receipt
    Check-Receipt quadDamagedReceipt Observed
    Save-PatrickWarmReceipt $shared $build Native @{Status='Running'}
    $script:fixture = $quad.Replace('host_failures=0','host_failures=1')
    Check-Receipt quadHost Incomplete $false
    $script:fixture = $quad.Replace('quad_fallbacks=6','quad_fallbacks=7')
    Check-Receipt quadOnly Incomplete $false
    $script:fixture = $quad.Replace('quad_fallbacks=6','quad_fallbacks=bad')
    Check-Receipt quadMalformed Incomplete $false
    $script:fixture = $quad.Replace('quad_fallbacks=6','quad_fallbacks=6 quad_fallbacks=6')
    Check-Receipt quadDuplicate Incomplete $false
    $script:fixture = $good
    Check-Receipt restored Observed
    Check-Receipt restoredHit Ready
    # Condensed counters from the failing warm RDNA1 run. Never infer a
    # fallback from a warning or forgive a nonzero process exit in the UI.
    $evidence = "$temp\warm-run.log"
    $recorded = @"
INFO pipelines: those of the title's creations in earlier runs are queued listed=83044 queued=83044 quad_mask_variants=287 without_a_stored_shader=0
INFO pipelines: every queued one is made made=83333 loaded_with_blob=156885 skipped_with_blob=0 created_without_blob=0 manifest_skipped=0 shader_cache_hits=19066 shader_cache_misses=0
INFO pipelines: preload done, leaving made=83333 input_held=1 pending_pipelines=0 blobs_not_written=0 blobs_written=0 write_failed=0 no_blob_from_host=0 host_failures=6 stable=true
"@
    [IO.File]::WriteAllText($evidence,$recorded)
    if ((Get-PatrickPreloadEvidence $evidence $shared.Runtime 1).CanPlay -or
        (Get-PatrickPreloadEvidence $evidence $shared.Runtime 0).CanPlay) { throw 'Accepted a failed host batch.' }
    [IO.File]::WriteAllText($evidence,$recorded.Replace('host_failures=6','host_failures=0 quad_fallbacks=6'))
    $fixed = Get-PatrickPreloadEvidence $evidence $shared.Runtime 0
    if (!$fixed.CanPlay -or $fixed.QuadFallbacks -ne 6 -or $fixed.Made -ne 83333 -or
        (Get-PatrickPreloadEvidence $evidence $shared.Runtime 1).CanPlay) { throw 'Warm startup regression.' }
    Write-Host 'Passed warm skip, automatic generation, profile, hardware, scope, catalogue, manifest and host-failure checks.'
} finally {
    if ($shared) { $shared.Lease.Dispose() }
    if ([IO.Directory]::Exists($temp)) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
