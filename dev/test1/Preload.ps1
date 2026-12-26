# The runtime writes its exact denominator only after discovery. Report
# elapsed time even when scanning or waiting inside an AMD driver call.
function Invoke-ShaderWarmup {
    param([string]$Exe,[string]$GameFolder,[string]$Runtime,[string]$Cache,[string]$Name,[string]$ConsoleMode)
    $stdout = Join-Path $Runtime 'prepare-output.txt'
    $stderr = Join-Path $Runtime 'prepare-errors.txt'
    $record = Join-Path $Cache 'patrick-preload.txt'
    Assert-PlainPath $record
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $activity = "Preparing $Name shaders and driver pipelines"
    if ($env:PATRICK_REFRESH22) {
        Write-Host "Preparing newly observed shader pairs from the verified local replay." -ForegroundColor Cyan
    } else { Write-Host "$activity. Scanning game files..." -ForegroundColor Cyan }
    $folder = $GameFolder.TrimEnd('\') + '\.'
    # Start-Process -PassThru may lose ExitCode on Windows PowerShell 5.
    # Own the handle and drain both pipes concurrently while polling.
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $Exe
    $proc.StartInfo.Arguments = 'prepare-shaders --console ' + $ConsoleMode + ' --prepare-mode full "' + $folder + '"'
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.CreateNoWindow = $true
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
    $label = if ($env:PATRICK_REFRESH22) { 'Checking local replay for new pairs' } else { 'Scanning files or waiting for driver' }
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
    $lines = @(Get-Content -LiteralPath $stdout,$stderr | Where-Object {
        $_ -match '^(prepared\s+|skipped\s+|pipelines\s+|Patrick pair22|Patrick local|Patrick assets16|Patrick compute17|Patrick render17|Patrick variants|Patrick coverage|timing\s+|Shader preparation:|canaries\s+)'
    })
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
    Write-Host "$Name scan finished in $([int]$watch.Elapsed.TotalSeconds)s." -ForegroundColor Green
}
