# Run on Windows PowerShell 5.1 and pwsh. No game, network, GPU or real cache.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Prepare-Shaders.ps1"
$root = Join-Path ([IO.Path]::GetTempPath()) ('Patrick Warmup '+[guid]::NewGuid().ToString('N'))
$cache = Join-Path $root 'Test63\Cache\eefd504ae699'
$source = Join-Path $root 'profile\7952987A'
$fake = Join-Path $root 'stub.ps1'
try {
    [void][IO.Directory]::CreateDirectory("$source\storage")
    [void][IO.Directory]::CreateDirectory("$cache\pipelines")
    [IO.File]::WriteAllText("$source\settings.ini","[picture]`nupscaler_mode = native`n[layer]`npipeline_cache_dir = default`n")
    [IO.File]::WriteAllText("$source\storage\save","Original")
    [IO.File]::WriteAllText("$cache\pipelines\sentinel","Earlier contents")
    @'
$ErrorActionPreference = 'Stop'
if ($env:LARP_PRELOAD -ne '1' -or $env:LARP_PIPELINE_NO_HOLD -ne '0' -or $env:LARP_LOG -ne 'info' -or
    $env:PATRICK_GEOMETRY_CSV -or $env:LARP_INPUT_SCRIPT -or $env:LARP_SKIP_SHADOW_MESH -ne 'keep=3') { exit 13 }
$title = Join-Path $env:LARP_DATA_DIR '7952987A'
if ((Test-Path -LiteralPath "$title\storage") -or !(Test-Path -LiteralPath "$title\settings.ini")) { exit 14 }
if (![IO.File]::Exists("$env:LARP_CACHE_DIR\pipelines\sentinel")) { exit 15 }
[IO.File]::WriteAllText("$title\changed","Disposable")
[Console]::Out.WriteLine('synthetic session')
[Console]::Error.WriteLine('INFO pipeline warm manifest: loaded, pipelines with a blob on disk are passed over undescribed entries=8')
[Console]::Error.WriteLine("INFO pipelines: those of the title's creations in earlier runs are queued listed=9 queued=9 without_a_stored_shader=0")
[Console]::Error.WriteLine('INFO pipelines: every queued one is made, the title gets its input made=12 loaded_with_blob=3 skipped_with_blob=2 created_without_blob=7 manifest_skipped=1 shader_cache_hits=4 shader_cache_misses=6')
[Console]::Error.WriteLine('INFO pipelines: preload done, leaving made=12 blobs_not_written=0')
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
    $vars['LARP_INPUT_SCRIPT'] = 'unwanted'
    $vars.Remove('LARP_PIPELINE_CACHE_DIR')
    $vars.Remove('LARP_PRELOAD')
    foreach ($catalog in 'pipelines','shaders') {
        $tag = if ($catalog -eq 'pipelines') { 'VICPSOS1' } else { 'VICPSHD1' }
        $bytes = [Text.Encoding]::ASCII.GetBytes($tag) + [BitConverter]::GetBytes([int]1) + [byte]42
        [IO.File]::WriteAllBytes("$cache\pipelines\created-$catalog.bin",[byte[]]$bytes)
    }
    $report = Invoke-PatrickPreload -StartInfo $info -RunDirectory "$root\run 1"
    if ($report.Status -ne 'Observed' -or $report.Made -ne 12 -or $report.Listed -ne 9 -or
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
    if ($start.PipelineCatalogBytes -ne 13 -or $start.Startup -or $end.Startup.Listed -ne 9 -or
        $end.Startup.ManifestState -ne 'Loaded' -or $end.Startup.MissingShaders -ne 0) { throw 'Bad drive cache observation.' }
    [IO.File]::WriteAllText($log,($good -replace 'blobs_not_written=0','blobs_not_written=3'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Pending writes accepted.' }
    [IO.File]::WriteAllText($log,($good -replace 'preload done, leaving','aborted'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Unconfirmed') { throw 'Missing exit evidence accepted.' }
    [IO.File]::WriteAllText($log,($good -replace 'without_a_stored_shader=0','without_a_stored_shader=1'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Missing shader accepted.' }
    [IO.File]::WriteAllText($log,($good -replace 'listed=9 queued=9','listed=0 queued=0'))
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Observed') { throw 'Startup batch rejected on first run.' }
    [IO.File]::WriteAllText($log,$good)
    if ((Get-PatrickPreloadEvidence $log $cache 1).Status -ne 'Failed') { throw 'Nonzero exit accepted.' }
    [IO.File]::WriteAllText("$cache\pipelines\created-pipelines.bin",'VICPSOS1')
    if ((Get-PatrickPreloadEvidence $log $cache 0).Status -ne 'Incomplete') { throw 'Empty catalog accepted.' }
    $vars['LARP_CACHE_DIR'] = "$root\SharedCache"
    try { Invoke-PatrickPreload $info "$root\run 2"; throw 'Older cache accepted.' }
    catch { if ($_.Exception.Message -notlike 'Preload requires the isolated*') { throw } }
    Write-Host 'Passed Navi preload isolation, catalog and evidence checks.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Force -Recurse }
}
