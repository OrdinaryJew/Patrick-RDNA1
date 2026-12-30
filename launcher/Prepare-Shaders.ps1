# The persistent path uses the renderer and its own scoped cache. A temporary
# "translate --pipelines" run cannot establish that its PSOs will be reusable.
function Get-PatrickCatalog([string]$Path,[string]$Tag) {
    $empty = [pscustomobject]@{ Bytes=0L; Records=0L }
    if (![IO.File]::Exists($Path)) { return $empty }
    # Walk the entire length-prefixed stream without materializing shader bodies.
    # Only Navi can resolve the shader references and interpret the body of a PSO.
    $reader = [IO.BinaryReader]::new([IO.File]::OpenRead($Path))
    try {
        $file = $reader.BaseStream
        if ([Text.Encoding]::ASCII.GetString($reader.ReadBytes(8)) -cne $Tag) { return $empty }
        $end = $file.Length
        $count = 0L
        while ($file.Position -lt $end) {
            if ($end - $file.Position -lt 4) { return $empty }
            $size = [long]$reader.ReadUInt32()
            if (!$size -or $size -gt ($end - $file.Position)) { return $empty }
            [void]$file.Seek($size,[IO.SeekOrigin]::Current)
            $count++
        }
        if (!$count) { return $empty }
        return [pscustomobject]@{ Bytes=$end; Records=$count }
    } finally { $reader.Dispose() }
}

function Save-PatrickCacheState([string]$Cache,[string]$Session,[ValidateSet('before','after')][string]$Phase) {
    # Observe only at the drive boundary. Recovery must never sample a later run's cache.
    try {
        $state = [ordered]@{
            Phase=$Phase
            Utc=[datetime]::UtcNow.ToString('o')
            Scope='Complete record framing. Zero means missing, empty or incomplete. Counts do not establish reuse.'
        }
        if ($Phase -eq 'after' -and [IO.File]::Exists("$Session\play.err")) {
            $startup = Get-PatrickPreloadEvidence "$Session\play.err" $Cache 0
            $state['Startup'] = $startup | Select-Object Listed,Queued,MissingShaders,ManifestState,ManifestEntries,CacheWarning
            $state['PipelineCatalogBytes'] = $startup.PipelineCatalogBytes
            $state['ShaderCatalogBytes'] = $startup.ShaderCatalogBytes
        } else {
            $state['PipelineCatalogBytes'] = (Get-PatrickCatalog "$Cache\pipelines\created-pipelines.bin" 'VICPSOS1').Bytes
            $state['ShaderCatalogBytes'] = (Get-PatrickCatalog "$Cache\pipelines\created-shaders.bin" 'VICPSHD1').Bytes
        }
        $state | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$Session\cache-$Phase.json" -Encoding UTF8
    } catch { Write-Warning "Unable to record the pipeline catalogue sizes. $_" }
}

function Get-PatrickPreloadEvidence([string]$LogPath,[string]$Cache,[int]$ExitCode) {
    $pipelines = Get-PatrickCatalog "$Cache\pipelines\created-pipelines.bin" 'VICPSOS1'
    $shaders = Get-PatrickCatalog "$Cache\pipelines\created-shaders.bin" 'VICPSHD1'
    $r = [ordered]@{
        Status='Unconfirmed'; ExitCode=$ExitCode; Listed=$null; Queued=$null; MissingShaders=$null
        Made=$null; Drained=$null; InputHeld=$null; PendingPipelines=$null; PendingWrites=$null
        BlobsWritten=$null; WriteFailures=$null; MissingBlobs=$null
        ShaderCacheHits=$null; ShaderCacheMisses=$null
        ManifestSkipped=$null; ManifestEntries=$null; ManifestState='Unknown'
        CreatedWithoutBlob=$null; LoadedWithBlob=$null; SkippedWithBlob=$null
        PipelineCatalogBytes=$pipelines.Bytes; PipelineRecords=$pipelines.Records
        ShaderCatalogBytes=$shaders.Bytes; ShaderRecords=$shaders.Records
        CacheWarning=$false; InvalidEvidence=$false
    }
    $listed = @{listed='Listed'; queued='Queued'; without_a_stored_shader='MissingShaders'}
    $drained = @{made='Drained'; shader_cache_hits='ShaderCacheHits'; shader_cache_misses='ShaderCacheMisses'
        manifest_skipped='ManifestSkipped'; created_without_blob='CreatedWithoutBlob'
        loaded_with_blob='LoadedWithBlob'; skipped_with_blob='SkippedWithBlob'}
    $done = @{made='Made'; input_held='InputHeld'; pending_pipelines='PendingPipelines'
        blobs_not_written='PendingWrites'; blobs_written='BlobsWritten'
        write_failed='WriteFailures'; no_blob_from_host='MissingBlobs'}
    $step = 0
    foreach ($raw in [IO.File]::ReadLines($LogPath)) {
        $line = $raw -replace '\x1B\[[0-9;]*m',''
        if ($line -match 'listed creations could not be read|pipeline creations: the list for the next start is not saved|pipeline warm manifest: (not saved|off\b)|pipeline blobs: (the native adapter or driver identity is unavailable|off\b|the host gave none|no thread to write|an entry was not written)|pipeline blobs: (?:.*)failed|driver.s compiler crashed|no thread to queue the listed ones') {
            $r.CacheWarning = $true
        }
        if ($line.Contains('pipeline warm manifest: loaded,')) {
            $r.ManifestState = 'Loaded'
            if ($line -match '\bentries=([0-9]{1,18})(?:\s|$)') { $r.ManifestEntries = [long]$Matches[1] }
        } elseif ($line.Contains('pipeline warm manifest: made under another build')) {
            $r.ManifestState = 'Stale'
        }
        if ($line.Contains('pipelines: those of the title')) { $fields = $listed; $expected = 0 }
        elseif ($line.Contains('pipelines: every queued one is made')) { $fields = $drained; $expected = 1 }
        elseif ($line.Contains('pipelines: preload done, leaving')) { $fields = $done; $expected = 2 }
        else { continue }
        if ($step -ne $expected) { $r.InvalidEvidence = $true }
        $step++
        foreach ($key in $fields.Keys) {
            $values = [regex]::Matches($line,'(?:^|\s)'+$key+'=(\S+)')
            if ($values.Count -ne 1 -or $values[0].Groups[1].Value -cnotmatch '^[0-9]{1,18}$') {
                $r.InvalidEvidence = $true
                continue
            }
            $r[$fields[$key]] = [long]$values[0].Groups[1].Value
        }
    }
    if ($ExitCode -ne 0) { $r.Status = 'Failed' }
    elseif ($null -ne $r.Made) {
        $r.Status = 'Incomplete'
        # A catalogue may have grown since startup. Previously known creations
        # can be satisfied from a warm manifest even with zero new writes.
        $hasWork = $r.Made -gt 0 -or $r.Listed -gt 0
        $hasBlobs = $r.BlobsWritten -gt 0 -or $r.LoadedWithBlob -gt 0 -or $r.SkippedWithBlob -gt 0 -or
            ($r.ManifestSkipped -gt 0 -and $r.ManifestState -eq 'Loaded' -and $r.ManifestEntries -gt 0)
        if ($step -eq 3 -and !$r.InvalidEvidence -and !$r.CacheWarning -and $hasWork -and $hasBlobs -and
            $r.InputHeld -eq 1 -and $r.Drained -eq $r.Made -and $r.PendingPipelines -eq 0 -and
            $r.PendingWrites -eq 0 -and $r.WriteFailures -eq 0 -and $r.MissingBlobs -eq 0 -and
            $r.MissingShaders -eq 0 -and $r.Queued -eq $r.Listed -and
            $r.PipelineRecords -gt 0 -and $r.PipelineRecords -ge $r.Listed -and $r.ShaderRecords -gt 0) {
            $r.Status = 'Observed'
        }
    }
    return [pscustomobject]$r
}

function New-PatrickPreloadStartInfo {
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
    if (!$cache.EndsWith('\Prerelease-1.0.2\SharedCache\Navi\eefd504ae699\v1\Runtime',[StringComparison]::OrdinalIgnoreCase) -or $vars['LARP_PIPELINE_CACHE_DIR']) {
        throw 'Preload requires the isolated Patrick Navi shared runtime cache.'
    }
    foreach ($base in $run,$cache,"$cache\pipelines","$cache\shaders") {
        $dir = [IO.DirectoryInfo]::new($base)
        while ($dir) {
            if ($dir.Exists -and ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Redirected preload directory $dir" }
            $dir = $dir.Parent
        }
    }
    $ini = Join-Path $vars['LARP_DATA_DIR'] '7952987A\settings.ini'
    # An empty value and "default" both select the runtime cache. Never
    # consume the next INI key as part of an empty pipeline_cache_dir.
    # Read the small preset before validation. An exception inside a lazy
    # ReadLines traversal can leave the handle open in Windows PowerShell.
    if ([IO.FileInfo]::new($ini).Length -gt 1MB) { throw 'Unexpected preload settings size.' }
    foreach ($line in [IO.File]::ReadAllLines($ini)) {
        if ($line -match '^\s*pipeline_cache_dir\s*=(.*)$' -and
            $Matches[1] -notmatch '^\s*(?:default|"(?:default)?")?\s*(?:[;#].*)?$') {
            throw 'Preload cannot use a custom pipeline cache directory.'
        }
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
    foreach ($name in @($child.Keys)) {
        if ($name -like 'PATRICK_*' -or $name -in 'LARP_INPUT_SCRIPT','LARP_SETTINGS_SWEEP') { $child.Remove($name) }
    }
    $child['LARP_DATA_DIR'] = $data
    $child['LARP_PRELOAD'] = '1'
    $child['LARP_PIPELINE_NO_HOLD'] = '0'
    $child['LARP_PRELOAD_FLUSH_S'] = '120'
    $child['LARP_LOG'] = 'info'
    return $info
}

function Invoke-PatrickPreload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][Diagnostics.ProcessStartInfo]$StartInfo,
        [Parameter(Mandatory)][string]$RunDirectory
    )
    $ErrorActionPreference = 'Stop'
    $run = [IO.Path]::GetFullPath($RunDirectory)
    $info = New-PatrickPreloadStartInfo $StartInfo $run
    $cache = $info.EnvironmentVariables['LARP_CACHE_DIR']
    $stdout = Join-Path $run 'preload-out.log'
    $stderr = Join-Path $run 'preload-err.log'
    $summary = Join-Path $run 'preload-summary.json'
    Assert-PatrickProfile $info "$run\preload-data\7952987A" $cache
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
        Write-Host "Navi finished its preload queue. Previously listed: $($result.Listed). Finished in this batch: $($result.Made). Blobs written: $($result.BlobsWritten). New scenes can still compile shaders."
    } else {
        Write-Warning "Preload $($result.Status). Exit $code. Check $summary and $stderr."
    }
    return $result
}
