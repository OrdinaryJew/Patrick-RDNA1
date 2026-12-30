# Run on Windows PowerShell 5.1 and pwsh. No game, network, GPU or real cache.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Prepare-Shaders.ps1"
$root = Join-Path ([IO.Path]::GetTempPath()) ('Patrick Warmup '+[guid]::NewGuid().ToString('N'))
$cache = Join-Path $root 'Prerelease-1.0.2\SharedCache\Navi\eefd504ae699\v1\Runtime'
$source = Join-Path $root 'profile\7952987A'
$fake = Join-Path $root 'stub.ps1'
function Assert-PatrickProfile($Info,$Profile,$Cache) {
    if ($Info.EnvironmentVariables['LARP_CACHE_DIR'] -ne $Cache -or
        $Profile -ne "$root\run 1\preload-data\7952987A" -or
        $Info.EnvironmentVariables['LARP_DATA_DIR'] -ne "$root\run 1\preload-data") { throw 'Wrong warmup config probe.' }
    $script:probed = $true
}
try {
    [void][IO.Directory]::CreateDirectory("$source\storage")
    [void][IO.Directory]::CreateDirectory("$cache\pipelines")
    [IO.File]::WriteAllText("$source\settings.ini","[picture]`nupscaler_mode = native`n[layer]`npipeline_cache_dir = default ; Navi`n")
    [IO.File]::WriteAllText("$source\storage\save","Original")
    [IO.File]::WriteAllText("$cache\pipelines\sentinel","Earlier contents")
    @'
$ErrorActionPreference = 'Stop'
if ($env:LARP_PRELOAD -ne '1' -or $env:LARP_PIPELINE_NO_HOLD -ne '0' -or $env:LARP_LOG -ne 'info' -or
    $env:PATRICK_GEOMETRY_CSV -or $env:PATRICK_STATIC_CACHE -or $env:LARP_PRELOAD_FLUSH_S -ne '120' -or
    $env:LARP_INPUT_SCRIPT -or $env:LARP_SKIP_SHADOW_MESH -ne 'keep=3') { exit 13 }
$title = Join-Path $env:LARP_DATA_DIR '7952987A'
if ((Test-Path -LiteralPath "$title\storage") -or !(Test-Path -LiteralPath "$title\settings.ini")) { exit 14 }
if (![IO.File]::Exists("$env:LARP_CACHE_DIR\pipelines\sentinel")) { exit 15 }
[IO.File]::WriteAllText("$title\changed","Disposable")
[Console]::Out.WriteLine('synthetic session')
[Console]::Error.WriteLine('INFO pipeline warm manifest: loaded, pipelines with a blob on disk are passed over undescribed entries=8')
[Console]::Error.WriteLine("INFO pipelines: those of the title's creations in earlier runs are queued listed=9 queued=9 without_a_stored_shader=0")
[Console]::Error.WriteLine('INFO pipelines: every queued one is made made=12 loaded_with_blob=3 skipped_with_blob=2 created_without_blob=7 manifest_skipped=1 shader_cache_hits=4 shader_cache_misses=6')
[Console]::Error.WriteLine('INFO pipelines: preload done, leaving made=12 input_held=1 pending_pipelines=0 blobs_not_written=0 blobs_written=7 write_failed=0 no_blob_from_host=0')
exit 0
'@ | Set-Content -LiteralPath $fake -Encoding ASCII
    $exe = (Get-Process -Id $PID).Path
    $info = [Diagnostics.ProcessStartInfo]::new($exe,('-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "'+$fake+'"'))
    $info.UseShellExecute = $false
    $info.WorkingDirectory = $root
    $vars = $info.EnvironmentVariables
    $vars['LARP_DATA_DIR'] = "$root\profile"
    $vars['LARP_CACHE_DIR'] = $cache
    $vars['LARP_SKIP_SHADOW_MESH'] = 'keep=3'
    $vars['LARP_PIPELINE_NO_HOLD'] = '1'
    $vars['PATRICK_GEOMETRY_CSV'] = "$root\must-not-exist.csv"
    $vars['PATRICK_STATIC_CACHE'] = "$root\must-not-exist.bin"
    $vars['LARP_INPUT_SCRIPT'] = 'unwanted'
    $vars.Remove('LARP_PIPELINE_CACHE_DIR')
    $vars.Remove('LARP_PRELOAD')
    foreach ($catalog in 'pipelines','shaders') {
        $tag = if ($catalog -eq 'pipelines') { 'VICPSOS1' } else { 'VICPSHD1' }
        $bytes = [Text.Encoding]::ASCII.GetBytes($tag)
        if ($catalog -eq 'pipelines') {
            # Nine complete records with one stage and no graphics state.
            $bytes += (([BitConverter]::GetBytes([int]11) + [byte[]]@(1,0,0,0,0,0,0,0,0,0,0)) * 9)
        } else {
            $bytes += [BitConverter]::GetBytes([int]1) + [byte]42
        }
        [IO.File]::WriteAllBytes("$cache\pipelines\created-$catalog.bin",[byte[]]$bytes)
    }
    $report = Invoke-PatrickPreload -StartInfo $info -RunDirectory "$root\run 1"
    if (!$script:probed -or $report.Status -ne 'Observed' -or $report.Made -ne 12 -or $report.Listed -ne 9 -or
        $report.PipelineRecords -ne 9 -or $report.BlobsWritten -ne 7 -or $report.InputHeld -ne 1 -or
        $report.ShaderCacheHits -ne 4 -or $report.ManifestSkipped -ne 1 -or $report.ShaderCatalogBytes -ne 13 -or
        $report.ManifestState -ne 'Loaded' -or $report.ManifestEntries -ne 8) {
        throw ("Unexpected preload report " + ($report | ConvertTo-Json))
    }
    if ($vars['LARP_PRELOAD'] -or $vars['LARP_PIPELINE_NO_HOLD'] -ne '1' -or $vars['LARP_DATA_DIR'] -ne "$root\profile" -or
        [IO.File]::Exists("$source\changed") -or ![IO.File]::Exists("$root\run 1\preload-data\7952987A\changed") -or
        [IO.File]::ReadAllText("$source\storage\save") -ne 'Original' -or
        [IO.File]::ReadAllText("$cache\pipelines\sentinel") -ne 'Earlier contents') { throw 'State leaked outside warmup.' }
    $log = Join-Path $root 'fixture.log'
    $good = [IO.File]::ReadAllText("$root\run 1\preload-err.log")
    Save-PatrickCacheState $cache $root before
    [IO.File]::WriteAllText("$root\play.err",$good)
    Save-PatrickCacheState $cache $root after
    $start = Get-Content "$root\cache-before.json" -Raw | ConvertFrom-Json
    $end = Get-Content "$root\cache-after.json" -Raw | ConvertFrom-Json
    if ($start.PipelineCatalogBytes -ne 143 -or $start.Startup -or $end.Startup.Listed -ne 9 -or
        $end.Startup.ManifestState -ne 'Loaded' -or $end.Startup.MissingShaders -ne 0) { throw 'Bad drive cache observation.' }
    $badCases = @{
        'input_held=1'='input_held=0'
        'pending_pipelines=0'='pending_pipelines=1'
        'blobs_not_written=0'='blobs_not_written=3'
        'no_blob_from_host=0'='no_blob_from_host=1'
        'write_failed=0'='write_failed=1'
        'blobs_written=7'='blobs_written=7.2'
        'shader_cache_hits=4'='shader_cache_hits=4 shader_cache_hits=4'
        'loaded_with_blob=3'=''
        'leaving made=12'='leaving made=11'
        'listed=9 queued=9'='listed=10 queued=10'
        'queued=9'='queued=8'
        'without_a_stored_shader=0'='without_a_stored_shader=1'
    }
    foreach ($key in $badCases.Keys) {
        [IO.File]::WriteAllText($log,$good.Replace($key,$badCases[$key]))
        if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw "Invalid $key accepted." }
    }
    [IO.File]::WriteAllText($log,($good+$good))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Multiple sessions accepted.' }
    [IO.File]::WriteAllText($log,($good+"WARN pipeline warm manifest: not saved"))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Failed cache write accepted.' }
    [IO.File]::WriteAllText($log,($good -replace 'preload done, leaving','aborted'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Unconfirmed') { throw 'Missing exit evidence accepted.' }
    $warm = $good -replace 'blobs_written=7','blobs_written=0' -replace 'created_without_blob=7','created_without_blob=0'
    [IO.File]::WriteAllText($log,$warm)
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Observed') { throw 'Warm run with no new writes rejected.' }
    [IO.File]::WriteAllText($log,($warm -replace '(loaded_with_blob|skipped_with_blob|manifest_skipped)=\d+','$1=0'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'No durable pipeline evidence.' }
    [IO.File]::WriteAllText($log,($good -replace 'listed=9 queued=9','listed=0 queued=0'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Observed') { throw 'Startup batch rejected on first run.' }
    [IO.File]::WriteAllText($log,$good)
    if ((Get-PatrickPreloadEvidence $log $cache 1).Status -ne 'Failed') { throw 'Nonzero exit accepted.' }
    [IO.File]::AppendAllText("$cache\pipelines\created-pipelines.bin",'tail')
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Torn catalogue tail accepted.' }
    [IO.File]::WriteAllText("$cache\pipelines\created-pipelines.bin",'VICPSOS1')
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Empty catalog accepted.' }
    $vars['LARP_PIPELINE_CACHE_DIR'] = "$root\other"
    try { Invoke-PatrickPreload $info "$root\run 2"; throw 'Custom pipeline cache accepted.' }
    catch { if ($_.Exception.Message -notlike 'Preload requires the isolated*') { throw } }
    $vars.Remove('LARP_PIPELINE_CACHE_DIR')
    [IO.File]::AppendAllText("$source\settings.ini","pipeline_cache_dir = C:\Other`n")
    try { Invoke-PatrickPreload $info "$root\run 2"; throw 'Custom INI path accepted.' }
    catch { if ($_.Exception.Message -notlike 'Preload cannot use*') { throw } }
    # Failure must release the source INI immediately, even in a long-lived menu.
    $exclusive = [IO.File]::Open("$source\settings.ini",'Open','ReadWrite','None')
    $exclusive.Dispose()
    $vars['LARP_CACHE_DIR'] = "$root\Test63\Cache\eefd504ae699"
    try { Invoke-PatrickPreload $info "$root\run 2"; throw 'Older cache accepted.' }
    catch { if ($_.Exception.Message -notlike 'Preload requires the isolated*') { throw } }
    Write-Host 'Passed Navi preload isolation, catalog and evidence checks.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Force -Recurse }
}
