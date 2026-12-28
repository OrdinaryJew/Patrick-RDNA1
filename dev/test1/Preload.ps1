# The shared cache can outlive both test folders and native revisions.
# Keep the two compiler formats independent, append only rows from this
# build and publish atomically so an interruption retains the prior receipt.
function Save-PatrickCompilerRows37 {
    param([string]$Cache,[ValidatePattern('^[0-9a-f]{40}$')][string]$Build,
        [ValidateSet('patrick-compile36.txt','patrick-compute37.txt','patrick-compute39.txt','patrick-compute40.txt')][string]$File,
        [string]$Pattern,[string[]]$Rows)
    $path=Join-Path $Cache $File
    Assert-PlainPath $path
    $limit=if ($File -eq 'patrick-compute37.txt') { 512 } else { 4096 }
    $width=if ($File -eq 'patrick-compute37.txt') { 1024 } else { 2048 }
    $all=[Collections.Generic.List[string]]::new()
    $all.Add("Build=$Build")
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le (128+$limit*($width+2))) {
        $prior=[IO.File]::ReadAllLines($path)
        if ($prior.Length -and $prior[0] -ceq $all[0]) {
            for ($i=1;$i -lt $prior.Length -and $all.Count -le $limit;$i++) {
                if ($prior[$i].Length -le $width -and $prior[$i] -cmatch $Pattern) { $all.Add($prior[$i]) }
            }
        }
    }
    foreach ($line in $Rows) {
        if ($line.Length -le $width -and $line -cmatch $Pattern) { $all.Add($line) }
    }
    if ($all.Count -gt ($limit+1)) { $all.RemoveRange(1,$all.Count-$limit-1) }
    if ($all.Count -eq 1) { return }
    $temp=$path+'.'+[Guid]::NewGuid().ToString('N')+'.tmp'
    $backup=$temp+'.old'
    Assert-PlainPath $temp
    Assert-PlainPath $backup
    try {
        [IO.File]::WriteAllLines($temp,$all.ToArray(),[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($path)) {
            [IO.File]::Replace($temp,$path,$backup)
            [IO.File]::Delete($backup)
        } else { [IO.File]::Move($temp,$path) }
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

# The runtime writes its exact denominator only after discovery. Report
# elapsed time even when scanning or waiting inside an AMD driver call.
function Invoke-ShaderWarmup {
    param([string]$Exe,[string]$GameFolder,[string]$Runtime,[string]$Cache,[string]$Name,[string]$ConsoleMode,
        [string]$ReplayFile28,[switch]$Delta29)
    $replayOnly=$PSBoundParameters.ContainsKey('ReplayFile28')
    if ($replayOnly) {
        $stdout=Join-Path $Runtime 'replay28-stdout.txt'
        $stderr=Join-Path $Runtime 'replay28-stderr.txt'
        $record=Join-Path $Runtime 'replay28-output.txt'
        foreach ($path in $record,$stdout,$stderr) { Assert-PlainPath $path }
        if ([IO.File]::Exists($record)) { [IO.File]::Delete($record) }
        $expected=[IO.Path]::GetFullPath((Join-Path $env:LARP_CACHE_DIR 'pipelines\created-shaders.bin'))
        if ($Delta29) { $expected=[IO.Path]::GetFullPath((Join-Path $Runtime 'replay29-input.bin')) }
        if ($Name -ne 'PatrickUnified' -or $ReplayFile28 -ne $expected -or $ReplayFile28 -match '["\r\n]') {
            throw 'Invalid recorded shader replay source.'
        }
        Assert-PlainPath $ReplayFile28
        if (![IO.File]::Exists($ReplayFile28) -or [IO.FileInfo]::new($ReplayFile28).Length -le 0) {
            throw 'No recorded shader stream is available in the selected cache.'
        }
    } else {
        $stdout = Join-Path $Runtime 'prepare-output.txt'
        $stderr = Join-Path $Runtime 'prepare-errors.txt'
        $record = Join-Path $Cache 'patrick-preload.txt'
    }
    Assert-PlainPath $record
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $activity = "Preparing $Name shaders and driver pipelines"
    if ($replayOnly) {
        if ($Delta29) { Write-Host 'Preparing the selected shader changes only.' -ForegroundColor Cyan }
        else { Write-Host 'Checking shader containers from local pipeline history.' -ForegroundColor Cyan }
    } elseif ($env:PATRICK_REFRESH22) {
        Write-Host "Preparing newly observed shader pairs from the verified local replay." -ForegroundColor Cyan
    } else { Write-Host "$activity. Scanning game files..." -ForegroundColor Cyan }
    $folder = $GameFolder.TrimEnd('\') + '\.'
    # Start-Process -PassThru may lose ExitCode on Windows PowerShell 5.
    # Own the handle and drain both pipes concurrently while polling.
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $Exe
    $proc.StartInfo.Arguments = if ($replayOnly) {
        'prepare-shaders --console ' + $ConsoleMode + ' --prepare-mode fast "' + $ReplayFile28 + '"'
    } else {
        'prepare-shaders --console ' + $ConsoleMode + ' --prepare-mode full "' + $folder + '"'
    }
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.CreateNoWindow = $true
    $compute37=$env:PATRICK_COMPUTE37 -ceq '1' -and $Name -ceq 'PatrickUnified'
    if ($compute37) {
        # Full preparation, incremental history replay and pair refresh must
        # compile under the same two nested scopes used during both drives.
        $proc.StartInfo.EnvironmentVariables['PATRICK_KERNEL36']='1'
        $proc.StartInfo.EnvironmentVariables['PATRICK_COMPUTE37']='1'
    }
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $single=$Name -in 'PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified'
    $inline=$false
    if ($single) {
        . "$PSScriptRoot\..\test9\Progress.ps1"
        try { $inline=$Host.Name -eq 'ConsoleHost' -and ![Console]::IsOutputRedirected -and [Console]::WindowWidth -gt 1 }
        catch { $inline=$false }
    }
    $started = $false
    $outFile = $errFile = $null
    $lastPrint = -10
    $lastSize = -1
    $lastChange = 0
    $label = if ($replayOnly) { 'Checking recorded shaders' } elseif ($env:PATRICK_REFRESH22) { 'Checking local replay for new pairs' } else { 'Scanning files or waiting for driver' }
    $pct = -1
    try {
        $outFile = [IO.FileStream]::new($stdout,'Create','Write','ReadWrite',1)
        $errFile = [IO.FileStream]::new($stderr,'Create','Write','ReadWrite',1)
        $started = $proc.Start()
        if (!$started) { throw 'Unable to start shader preparation' }
        $copyOut = $proc.StandardOutput.BaseStream.CopyToAsync($outFile)
        $copyErr = $proc.StandardError.BaseStream.CopyToAsync($errFile)
        while (!$proc.WaitForExit(1000)) {
            $sec = [int]$watch.Elapsed.TotalSeconds
            $size = (Get-Item -LiteralPath $stdout).Length + (Get-Item -LiteralPath $stderr).Length
            if ($size -ne $lastSize) {
                $lastChange = $sec
                $lastSize = $size
                foreach ($file in $stdout,$stderr) {
                    foreach ($line in (Get-Content -LiteralPath $file -Tail 15)) {
                        if ($pct -lt 0 -and $line -match 'files scanned: (\d+), unique shaders: (\d+), processed: (\d+)') {
                            $label = "$($Matches[1]) files, $($Matches[2]) unique, $($Matches[3]) processed"
                        }
                        if ($line -match 'PROGRESS\s+(\d+)/(\d+)' -and [long]$Matches[2] -gt 0) {
                            $label = "$($Matches[1]) of $($Matches[2])"
                            $pct = [math]::Min(99,[math]::Floor(100.0*[long]$Matches[1]/[long]$Matches[2]))
                        }
                    }
                }
            }
            $msg = "$label | $sec seconds elapsed | $($sec-$lastChange)s since output"
            if ($inline) {
                try {
                    $width=[Math]::Min([Console]::WindowWidth,[Console]::BufferWidth)
                    $row=Format-PatrickProgress $width $Name $sec $pct $label ($sec-$lastChange)
                    [Console]::Write([string][char]13 + $row)
                } catch { $inline=$false }
            }
            if (!$inline) {
                if (!$single) { Write-Progress -Id 42 -Activity $activity -Status $msg -PercentComplete $pct }
                if ($sec-$lastPrint -ge 10) { Write-Host "$Name | $msg"; $lastPrint = $sec }
            }
        }
        $proc.WaitForExit()
        $copyOut.Wait()
        $copyErr.Wait()
        $code = $proc.ExitCode
    } finally {
        if ($inline) {
            try { [Console]::Write([string][char]13 + (' ' * ([Math]::Max(1,[Math]::Min([Console]::WindowWidth-1,112)))) + [char]13) }
            catch { Write-Host '' }
        }
        if (!$single) { Write-Progress -Id 42 -Activity $activity -Completed }
        if ($started -and !$proc.HasExited) { $proc.Kill(); $proc.WaitForExit() }
        if ($outFile) { $outFile.Dispose() }
        if ($errFile) { $errFile.Dispose() }
        $proc.Dispose()
    }
    $pattern36='^Patrick (?:compute36|pixel36|body36) shader=[0-9a-f]{16} [0-9a-z_= ]+$'
    $pattern37='^Patrick compute37 shader=(?:39f0e9aeb156a61c|8bbcbda6008eaa37) wave=32 [0-9a-z_= ]+$'
    $pattern40='^Patrick (?:compute40|body40) shader=[0-9a-f]{16} [0-9a-z_= ]+$'
    $checks40 = [Collections.Generic.List[string]]::new()
    $pattern39='^Patrick (?:compute39|body39) shader=[0-9a-f]{16} [0-9a-z_= ]+$'
    $checks39 = [Collections.Generic.List[string]]::new()
    $checks37 = [Collections.Generic.List[string]]::new()
    $checks36 = [Collections.Generic.List[string]]::new()
    $checks32 = [Collections.Generic.List[string]]::new()
    $lines = @(Get-Content -LiteralPath $stdout,$stderr | Where-Object {
        if ($env:PATRICK_COMPUTE40 -eq '1' -and $_.Length -le 1024 -and $_ -cmatch $pattern40 -and $checks40.Count -lt 1024) {
            $checks40.Add([string]$_)
        }
        if ($env:PATRICK_COMPUTE39 -eq '1' -and $_.Length -le 1024 -and $_ -cmatch $pattern39 -and $checks39.Count -lt 1024) {
            $checks39.Add([string]$_)
        }
        if ($compute37 -and $_.Length -le 1024 -and $_ -cmatch $pattern37 -and $checks37.Count -lt 512) {
            $checks37.Add([string]$_)
        }
        if ($env:PATRICK_BUILD36 -and $_.Length -le 2048 -and $_ -cmatch $pattern36 -and $checks36.Count -lt 4096) {
            $checks36.Add([string]$_)
        }
        if ($_ -cmatch 'Patrick compute3[23] candidate ' -and $checks32.Count -lt 64) {
            $checks32.Add(($_ -replace '\x1B\[[0-9;]*m',''))
        }
        $_ -match '^(prepared\s+|skipped\s+|pipelines\s+|Patrick pair22|Patrick local|Patrick assets16|Patrick compute17|Patrick render17|Patrick variants|Patrick coverage|timing\s+|Shader preparation:|canaries\s+)'
    })
    # Keep a small build-bound compiler receipt in the shared cache even
    # when the normal preload report is frozen during incremental replay.
    $saveMasks32 = {
        if (!$code -and $env:PATRICK_BUILD36 -cmatch '^[a-f0-9]{40}$' -and $env:LARP_CACHE_DIR -and $Name -eq 'PatrickUnified') {
            if ($checks36.Count) {
                try {
                    Save-PatrickCompilerRows37 -Cache $env:LARP_CACHE_DIR -Build $env:PATRICK_BUILD36 -File 'patrick-compile36.txt' -Pattern $pattern36 -Rows $checks36.ToArray()
                    Write-Host "Patrick Compute    $($checks36.Count) full-rate compiler observations recorded."
                } catch { Write-Warning "Compiler statistics unavailable. $($_.Exception.Message)" }
            }
            if ($checks40.Count) {
                try {
                    Save-PatrickCompilerRows37 -Cache $env:LARP_CACHE_DIR -Build $env:PATRICK_BUILD36 -File 'patrick-compute40.txt' -Pattern $pattern40 -Rows $checks40.ToArray()
                    Write-Host "Patrick Compute 40    $($checks40.Count) translation observations."
                } catch { Write-Warning "Compiler statistics unavailable. $($_.Exception.Message)" }
            }
            if ($checks39.Count) {
                try {
                    Save-PatrickCompilerRows37 -Cache $env:LARP_CACHE_DIR -Build $env:PATRICK_BUILD36 -File 'patrick-compute39.txt' -Pattern $pattern39 -Rows $checks39.ToArray()
                    Write-Host "Patrick Compute 39    $($checks39.Count) translation observations."
                } catch { Write-Warning "Compiler statistics unavailable. $($_.Exception.Message)" }
            }
            if ($compute37 -and $checks37.Count) {
                try {
                    Save-PatrickCompilerRows37 -Cache $env:LARP_CACHE_DIR -Build $env:PATRICK_BUILD36 -File 'patrick-compute37.txt' -Pattern $pattern37 -Rows $checks37.ToArray()
                    Write-Host "Patrick Compute 37    $($checks37.Count) specialization reports recorded."
                } catch { Write-Warning "Compute specialization statistics unavailable. $($_.Exception.Message)" }
            }
        }
        if ($Name -eq 'PatrickUnified' -and ($lines -cmatch '^Patrick compute17 .* mask_pass=')) {
            try {
                $phase = if ($Delta29) { 'Delta' } elseif ($replayOnly) { 'Replay' } elseif ($env:PATRICK_REFRESH22) { 'Pairs' } else { 'Full' }
                # A Test 33 compiler always emits flow_pass, including
                # when warming its Test 32 control. Keep receipts separate.
                if ($lines -cmatch '^Patrick compute17 .* flow_pass=') {
                    & "$PSScriptRoot\..\test33\Masks.ps1" -Runtime $Runtime -Cache $env:LARP_CACHE_DIR -Phase $phase -Lines $lines -Checks $checks32.ToArray()
                } else {
                    & "$PSScriptRoot\..\test32\Masks.ps1" -Runtime $Runtime -Cache $env:LARP_CACHE_DIR -Phase $phase -Lines $lines -Checks $checks32.ToArray()
                }
            } catch { Write-Warning "Shader preparation succeeded but the compiler report could not be saved. $_" }
        }
    }
    if ($replayOnly) {
        # Only a successful native Fast pass can produce a replay receipt.
        # Never publish this as a full scan or overwrite the layout audit.
        if ($code -ne 0) { throw "Shader replay exited with code $code. See $stderr" }
        $summary=@($lines -cmatch '^prepared\s+')
        $local=@($lines -cmatch '^Patrick local ')
        if ($summary.Count -ne 1 -or $local.Count -ne 1 -or
            @($lines -cmatch '^timing\s+.* mode=Fast ').Count -ne 1 -or
            $local[0] -cnotmatch '^Patrick local containers=([1-9][0-9]{0,9}) mesh_variants=[0-9]{1,10} mesh_skipped=[0-9]{1,10}$') {
            throw "Missing or invalid native replay totals. See $stdout"
        }
        $containers=[long]$Matches[1]
        if ($summary[0] -cnotmatch '^prepared\s+([1-9][0-9]{0,9})/([1-9][0-9]{0,9}) shaders \(([0-9]{1,12}) cached, ([0-9]{1,12}) newly translated, 0 pipelines, ([0-9]{1,10}) skipped\)$' -or
            [long]$Matches[2] -ne $containers -or ([long]$Matches[1]+[long]$Matches[5]) -ne $containers -or
            ([long]$Matches[3]+[long]$Matches[4]) -eq 0) {
            throw "No consistent shader replay summary. See $stdout"
        }
        @("Trial=$Name","FinishedUTC=$([DateTime]::UtcNow.ToString('o'))","ExitCode=$code") + $lines |
            Set-Content -LiteralPath $record -Encoding ASCII
        & $saveMasks32
        Write-Host "Recorded shaders    $($summary[0])" -ForegroundColor Green
        return
    }
    @("Trial=$Name","FinishedUTC=$([DateTime]::UtcNow.ToString('o'))","ExitCode=$code") + $lines | Set-Content -LiteralPath $record
    if ($Name -in 'Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender') {
        $seed = Join-Path $Cache 'patrick-seed.txt'
        Assert-PlainPath $seed
        if (Test-Path -LiteralPath $seed -PathType Leaf) {
            Get-Content -LiteralPath $seed | Where-Object { $_ -match '^Seed(Inputs|Local|Unique)=\d+$' } | Add-Content -LiteralPath $record
        }
    }
    $lines | Where-Object { $_ -notmatch '^Patrick compute17 ' } | ForEach-Object {
        Write-Host ($_ -replace '^Patrick assets16 ', 'Patrick Assets ' -replace '^Patrick render17 ', 'Patrick Render ')
    }
    $compute=@($lines | Where-Object { $_ -match '^Patrick compute17 ' })
    if ($compute.Count) { Write-Host "Patrick Compute    $($compute.Count) compilation reports saved" }
    if ($code -ne 0) {
        Get-Content -LiteralPath $stderr -Tail 10 | Out-Host
        throw "Shader preparation exited with code $code. Check $stdout and $stderr"
    }
    if ($env:PATRICK_REFRESH22) {
        if (@($lines -cmatch '^Patrick pair22 completed=[1-9][0-9]* containers=[1-9][0-9]*$').Count -ne 1) {
            throw 'No valid completion receipt from the targeted pair refresh.'
        }
        & $saveMasks32
        return
    }
    if (($single -or $Name -in 'PatrickCore','PatrickLean','PatrickTune') -and !($lines -match '^Patrick local containers=[1-9]')) {
        throw "Local variant scan was not confirmed. Check $stdout before running the drive."
    }
    if (!($lines -match '^prepared\s+[1-9]\d*/[1-9]\d*\s+shaders')) {
        Get-Content -LiteralPath $stderr -Tail 10 | Out-Host
        throw "Shader preparation failed or no containers found. Exit $code. See $stdout and $stderr"
    }
    if ($lines -match ' (failed|driver_failed|deferred|skipped|mesh_skipped)=[1-9]| [1-9]\d* skipped|checks failed|checks deferred') {
        Write-Warning "Partial preparation for $Name. See $record"
    }
    & $saveMasks32
    Write-Host "$Name scan finished in $([int]$watch.Elapsed.TotalSeconds)s." -ForegroundColor Green
}
