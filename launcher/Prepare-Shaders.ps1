# Dot-source this file. Navi's "translate --pipelines" checks temporary PSOs, then
# drops them. The persistent path uses the real renderer and its own scoped cache.
function Get-PatrickCatalogBytes([string]$Path,[string]$Tag) {
    if (![IO.File]::Exists($Path)) { return 0L }
    $file = [IO.File]::OpenRead($Path)
    try {
        # The tag and one complete, non-empty length-prefixed record are evidence
        # of a catalog, never a claim that every subsequent record is intact.
        $header = New-Object byte[] 12
        if ($file.Read($header,0,12) -ne 12 -or [Text.Encoding]::ASCII.GetString($header,0,8) -cne $Tag) { return 0L }
        $size = [BitConverter]::ToUInt32($header,8)
        if (!$size -or $file.Length -lt (12L + $size)) { return 0L }
        return $file.Length
    } finally { $file.Dispose() }
}

function Save-PatrickCacheState([string]$Cache,[string]$Session,[ValidateSet('before','after')][string]$Phase) {
    # Observe only at the drive boundary. Recovery must never sample a later run's cache.
    try {
        $state = [ordered]@{
            Phase=$Phase
            Utc=[datetime]::UtcNow.ToString('o')
            PipelineCatalogBytes=Get-PatrickCatalogBytes "$Cache\pipelines\created-pipelines.bin" 'VICPSOS1'
            ShaderCatalogBytes=Get-PatrickCatalogBytes "$Cache\pipelines\created-shaders.bin" 'VICPSHD1'
            Scope='Size of catalogues with a complete first record. Zero means missing or incomplete. Size does not establish reuse.'
        }
        if ($Phase -eq 'after' -and [IO.File]::Exists("$Session\play.err")) {
            $startup = Get-PatrickPreloadEvidence "$Session\play.err" $Cache 0
            $state['Startup'] = $startup | Select-Object Listed,Queued,MissingShaders,ManifestState,ManifestEntries,CacheWarning
        }
        $state | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$Session\cache-$Phase.json" -Encoding UTF8
    } catch { Write-Warning "Unable to record the pipeline catalogue sizes. $_" }
}

function Get-PatrickPreloadEvidence([string]$LogPath,[string]$Cache,[int]$ExitCode) {
    $r = [ordered]@{
        Status='Unconfirmed'; ExitCode=$ExitCode; Listed=$null; Queued=$null; MissingShaders=$null
        Made=$null; PendingWrites=$null; ShaderCacheHits=$null; ShaderCacheMisses=$null
        ManifestSkipped=$null; ManifestEntries=$null; ManifestState='Unknown'
        CreatedWithoutBlob=$null; LoadedWithBlob=$null; SkippedWithBlob=$null
        PipelineCatalogBytes=Get-PatrickCatalogBytes "$Cache\pipelines\created-pipelines.bin" 'VICPSOS1'
        ShaderCatalogBytes=Get-PatrickCatalogBytes "$Cache\pipelines\created-shaders.bin" 'VICPSHD1'
        CacheWarning=$false
    }
    $listed = @{listed='Listed'; queued='Queued'; without_a_stored_shader='MissingShaders'}
    $drained = @{shader_cache_hits='ShaderCacheHits'; shader_cache_misses='ShaderCacheMisses'
        manifest_skipped='ManifestSkipped'; created_without_blob='CreatedWithoutBlob'
        loaded_with_blob='LoadedWithBlob'; skipped_with_blob='SkippedWithBlob'}
    $done = @{made='Made'; blobs_not_written='PendingWrites'}
    $exits = 0
    foreach ($raw in [IO.File]::ReadLines($LogPath)) {
        $line = $raw -replace '\x1B\[[0-9;]*m',''
        if ($line -match 'listed creations could not be read|pipeline creations: the list for the next start is not saved|pipeline warm manifest: not saved|pipeline blobs: (the native adapter or driver identity is unavailable|off\b|the host gave none|no thread to write|an entry was not written)|pipeline blobs: (?:.*)failed|driver.s compiler crashed|no thread to queue the listed ones') {
            $r.CacheWarning = $true
        }
        if ($line.Contains('pipeline warm manifest: loaded,')) {
            $r.ManifestState = 'Loaded'
            if ($line -match '\bentries=([0-9]+)\b') { $r.ManifestEntries = [long]$Matches[1] }
        } elseif ($line.Contains('pipeline warm manifest: made under another build')) {
            $r.ManifestState = 'Stale'
        }
        if ($line.Contains('pipelines: preload done, leaving')) { $fields = $done; $exits++ }
        elseif ($line.Contains('pipelines: those of the title')) { $fields = $listed }
        elseif ($line.Contains('pipelines: every queued one is made')) { $fields = $drained }
        else { continue }
        foreach ($key in $fields.Keys) {
            if ($line -match ('\b'+$key+'=([0-9]+)\b')) { $r[$fields[$key]] = [long]$Matches[1] }
        }
    }
    if ($ExitCode -ne 0) { $r.Status = 'Failed' }
    elseif ($exits -eq 1 -and $null -ne $r.PendingWrites -and $null -ne $r.Made) {
        $r.Status = 'Incomplete'
        if ($r.PendingWrites -eq 0 -and !$r.CacheWarning -and $r.MissingShaders -eq 0 -and
            $null -ne $r.Queued -and $r.Queued -eq $r.Listed -and $null -ne $r.ShaderCacheHits -and
            $null -ne $r.ShaderCacheMisses -and ($r.Made -gt 0 -or $r.Listed -gt 0) -and
            $r.PipelineCatalogBytes -gt 0 -and $r.ShaderCatalogBytes -gt 0) { $r.Status = 'Observed' }
    }
    return [pscustomobject]$r
}

function Invoke-PatrickPreload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][Diagnostics.ProcessStartInfo]$StartInfo,
        [Parameter(Mandatory)][string]$RunDirectory
    )
    $ErrorActionPreference = 'Stop'
    $run = [IO.Path]::GetFullPath($RunDirectory)
    $data = Join-Path $run 'preload-data'
    $stdout = Join-Path $run 'preload-out.log'
    $stderr = Join-Path $run 'preload-err.log'
    $summary = Join-Path $run 'preload-summary.json'
    foreach ($name in $data,$stdout,$stderr,$summary) {
        if (Test-Path -LiteralPath $name) { throw 'Preload requires a fresh run directory.' }
    }
    $vars = $StartInfo.EnvironmentVariables
    $cache = [IO.Path]::GetFullPath($vars['LARP_CACHE_DIR']).TrimEnd('\')
    if (!$cache.EndsWith('\Test63\Cache\eefd504ae699',[StringComparison]::OrdinalIgnoreCase) -or $vars['LARP_PIPELINE_CACHE_DIR']) {
        throw 'Preload requires the isolated Patrick Test 63 Navi cache.'
    }
    foreach ($base in $run,$cache,"$cache\pipelines","$cache\shaders") {
        $dir = [IO.DirectoryInfo]::new($base)
        while ($dir) {
            if ($dir.Exists -and ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Redirected preload directory $dir" }
            $dir = $dir.Parent
        }
    }
    $ini = Join-Path $vars['LARP_DATA_DIR'] '7952987A\settings.ini'
    if ([IO.File]::ReadAllText($ini) -match '(?im)^\s*pipeline_cache_dir\s*=\s*(?!default\s*$)\S') {
        throw 'Preload cannot use a custom pipeline cache directory.'
    }
    [void][IO.Directory]::CreateDirectory("$data\7952987A")
    [IO.File]::Copy($ini,"$data\7952987A\settings.ini",$false)
    # Reuse the drive's exact renderer profile. Only this child sees preload mode,
    # input hold and the disposable save directory. Keep both pipe drains concurrent.
    $info = [Diagnostics.ProcessStartInfo]::new($StartInfo.FileName,$StartInfo.Arguments)
    $info.WorkingDirectory = $StartInfo.WorkingDirectory
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $child = $info.EnvironmentVariables
    $child.Clear()
    foreach ($name in $vars.Keys) { $child[$name] = $vars[$name] }
    foreach ($name in 'PATRICK_GEOMETRY_CSV','LARP_INPUT_SCRIPT','LARP_SETTINGS_SWEEP') { $child.Remove($name) }
    $child['LARP_DATA_DIR'] = $data
    $child['LARP_PRELOAD'] = '1'
    $child['LARP_PIPELINE_NO_HOLD'] = '0'
    $child['LARP_PRELOAD_FLUSH_S'] = '120'
    $child['LARP_LOG'] = 'info'
    Write-Host 'Warming startup and previously seen Navi pipelines. The menu opens and exits automatically. Leave it running.'
    $out = $err = $process = $null
    try {
        $out = [IO.File]::Open($stdout,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
        $err = [IO.File]::Open($stderr,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
        $process = [Diagnostics.Process]::Start($info)
        $outTask = $process.StandardOutput.BaseStream.CopyToAsync($out)
        $errTask = $process.StandardError.BaseStream.CopyToAsync($err)
        $process.WaitForExit()
        $outTask.Wait()
        $errTask.Wait()
        $code = $process.ExitCode
    } finally {
        if ($process) { $process.Dispose() }
        if ($out) { $out.Dispose() }
        if ($err) { $err.Dispose() }
    }
    $result = Get-PatrickPreloadEvidence $stderr $cache $code
    $result | ConvertTo-Json | Set-Content -LiteralPath $summary -Encoding UTF8
    if ($result.Status -eq 'Observed') {
        Write-Host "Navi finished its preload queue. Previously listed: $($result.Listed). Finished in this batch: $($result.Made). New scenes can still compile shaders."
    } else {
        Write-Warning "Preload $($result.Status). Exit $code. Check $summary and $stderr."
    }
    return $result
}
