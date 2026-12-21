# One staged runtime for the warm-up, measured run and collection.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Warmup','Run','Capture','Collect')][string]$Action,
    [string]$Zip,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon,
    [switch]$ManualCapture,
    [switch]$SaveBenchmark,
    [string]$BaselineRuntime,
    [switch]$Route,
    [switch]$Marked,
    [ValidateSet('Indoor','FreeRoam','Demanding')][string]$Scene,
    [ValidateRange(30,600)][int]$Seconds=120,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Indexed',
    [ValidateSet('Release','Reserve','Spill','Control','Performance','Trace')][string]$Tuning = 'Release'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$homeDir = Join-Path $env:LOCALAPPDATA 'Patrick\Test16'
$pointer = Join-Path $homeDir 'current-runtime.txt'
if ($Action -eq 'Warmup') {
    $Zip = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16.ps1') -Package Candidate -LocalFile $Zip
    $stageArgs = @{ Zip = $Zip }
    foreach ($version in @(15,14,13,12,11,10,9,8)) {
        $prior = Join-Path $env:LOCALAPPDATA "Patrick\Test$version\current-runtime.txt"
        if (!(Test-Path -LiteralPath $prior -PathType Leaf)) { continue }
        $old = (Get-Content -LiteralPath $prior -Raw).Trim()
        if ($old -and (Test-Path -LiteralPath (Join-Path $old ".patrick-test$version-v080-candidate")) -and
            (Test-Path -LiteralPath (Join-Path $old 'Launch-LARP-NoMesh.ps1')) -and
            (Test-Path -LiteralPath (Join-Path $old 'SDL3.dll')) -and (Test-Path -LiteralPath (Join-Path $old 'data'))) {
            $stageArgs.Baseline = $old
            break
        }
    }
    if ($BaselineRuntime) { $stageArgs.Baseline = $BaselineRuntime }
    & (Join-Path $PSScriptRoot 'Stage-Patrick-Test16.ps1') @stageArgs
    Set-Content -LiteralPath (Join-Path (Get-Content -LiteralPath $pointer -Raw).Trim() 'mesh-mode.txt') -Value $MeshMode -Encoding ASCII
}
if (-not (Test-Path -LiteralPath $pointer -PathType Leaf)) { throw 'Run Warmup first to stage Test 16.' }
$runtime = (Get-Content -LiteralPath $pointer -Raw).Trim()
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test16-v080-candidate'))) { throw 'Staged Test 16 runtime is missing.' }
$modeFile = Join-Path $runtime 'mesh-mode.txt'
if ((Test-Path -LiteralPath $modeFile) -and !$PSBoundParameters.ContainsKey('MeshMode')) { $MeshMode = (Get-Content -LiteralPath $modeFile -Raw).Trim() }
$clock = Join-Path $runtime 'capture-clock.txt'
$active = Join-Path $runtime 'active-profile.txt'
if ($Action -in @('Run','Warmup')) {
    Write-Host "Test 16 runtime: $runtime ($MeshMode / $Tuning)"
} elseif (Test-Path $active) { Get-Content $active | Write-Host }
$csv = Join-Path $runtime 'Patrick-Test16-PresentMon.csv'
$session = Join-Path $runtime 'SceneCaptures'
if ($Action -eq 'Collect') {
    if ((Test-Path $session) -and (Test-Path (Join-Path $session 'markers.csv'))) {
        $output = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Patrick-Test16-Results-" + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
        if (Test-Path $active) { $label = (Get-Content $active | Where-Object { $_ -match '^Tuning=[A-Za-z0-9]+$' } | Select-Object -First 1); if ($label) { $output += '-' + ($label -replace '^Tuning=','') } }
        if (Test-Path (Join-Path $session 'markers.csv')) {
            New-Item -ItemType Directory -Force $output | Out-Null
            Copy-Item (Join-Path $session '*.csv') $output
            & (Join-Path $PSScriptRoot 'Mark-Patrick-Test16.ps1') -Session $session -Split
            if (!(Get-ChildItem $session -Directory)) {
                Copy-Item (Join-Path $runtime 'logs') $output -Recurse -ErrorAction SilentlyContinue
                Copy-Item $active $output -ErrorAction SilentlyContinue
                Copy-Item (Join-Path $runtime 'test16-runtime-build.txt') $output -ErrorAction SilentlyContinue
                Write-Warning 'No scored segments. Including available logs and marker history.'
            }
        }
        foreach ($part in (Get-ChildItem $session -Directory)) {
            $dest = Join-Path $output $part.Name
            & (Join-Path $PSScriptRoot 'Collect-Patrick-Test16Results.ps1') -RuntimeRoot $runtime -PresentMonCsv (Join-Path $part.FullName 'Patrick-Test16-PresentMon.csv') -SceneOutput $dest
        }
        Get-ChildItem $output -Recurse -Filter scene-summary.csv | ForEach-Object { Import-Csv $_.FullName } |
            Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $output 'all-scenes.csv')
        Compress-Archive -Path (Join-Path $output '*') -DestinationPath "$output.zip"
        Write-Host "Test 16 results saved to $output.zip" -ForegroundColor Green
        return
    }
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test16Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
    return
}
if ($Action -eq 'Capture') {
    if (-not $PresentMon) { $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16.ps1') -Package PresentMon }
    $game = @(Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') })
    if ($game.Count -ne 1) { throw 'Start the staged game and enter the world before capturing.' }
    if (Test-Path -LiteralPath $csv) { throw 'A capture already exists. Collect it before starting another run.' }
    if ($Marked) {
        if ($Route -or $Scene -or (Test-Path $session)) { throw 'Use -Marked alone on a fresh Run.' }
        & (Join-Path $PSScriptRoot 'Mark-Patrick-Test16.ps1') -Session $session -PresentMon $PresentMon -GameId $game[0].Id -Seconds $Seconds
        return
    }
    if (Test-Path (Join-Path $session 'markers.csv')) { throw 'A marked run already exists. Collect before relaunching.' }
    $duration = if ($Route) { 360 } else { 600 }
    if ($Scene) {
        if ($Route) { throw 'Select one scene or the scheduled route.' }
        $duration = $Seconds
        Write-Host "Return to the game now. Recording $Scene in 8 seconds for $duration seconds."
        Start-Sleep -Seconds 8
        if ($game[0].HasExited) { throw 'Game closed before capture.' }
        $part = Join-Path $session ($Scene + '-' + (Get-Date -Format 'HHmmss-fff'))
        New-Item -ItemType Directory -Force $part | Out-Null
        $csv = Join-Path $part 'Patrick-Test16-PresentMon.csv'
        $clock = Join-Path $part 'capture-clock.txt'
    } elseif (Test-Path $session) { throw 'Keep using -Scene for this launch.' }
    if ($Route) { Write-Host 'Follow the route by elapsed time. Indoor 0-120s, free roam 120-240s, demanding 240-360s.' }
    "CaptureStartUTC=$([datetime]::UtcNow.ToString('o'))" | Set-Content $clock
    @("Route=$($Route.IsPresent)","RequestedSeconds=$duration","Scene=$Scene") | Add-Content $clock
    & $PresentMon --process_id $game[0].Id --output_file $csv --timed $duration --terminate_after_timed
    "CaptureEndUTC=$([datetime]::UtcNow.ToString('o'))" | Add-Content $clock
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $csv)) { throw 'PresentMon capture failed. Collect the runtime logs anyway.' }
    Write-Host "Capture complete: $csv"
    return
}
if (-not (Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw "Game missing: $GameExe. Use Run -GameExe with the correct path." }
if (Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') }) { throw 'Close the current game before relaunching.' }
if ($Action -eq 'Run' -and !$ManualCapture -and (Get-Process -Name vodka -ErrorAction SilentlyContinue)) {
    throw 'Close other vodka.exe instances before automatic capture.'
}
if (Test-Path $session) {
    Move-Item -LiteralPath $session -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N')))
}
if (Test-Path -LiteralPath $csv) {
    Move-Item -LiteralPath $csv -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".csv"))
}
if (Test-Path $clock) { Move-Item $clock (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".txt")) }
$logs = Join-Path $runtime 'logs'
if (Test-Path -LiteralPath $logs) {
    Move-Item -LiteralPath $logs -Destination (Join-Path $runtime ("Previous-logs-" + [guid]::NewGuid().ToString('N')))
}
New-Item -ItemType Directory -Force -Path $logs | Out-Null
@("Tuning=$Tuning","MeshMode=$MeshMode","LaunchUTC=$([datetime]::UtcNow.ToString('o'))") | Set-Content $active
$launch = Join-Path $PSScriptRoot 'Run-Patrick-Test16.ps1'
$params = @{RuntimeRoot=$runtime; GameExe=$GameExe; MeshMode=$MeshMode; Tuning=$Tuning}
if ($Action -eq 'Run' -and $SaveBenchmark) {
    if ($ManualCapture) { throw 'Select SaveBenchmark or ManualCapture, not both.' }
    if (Get-Process -Name vodka -ErrorAction SilentlyContinue) { throw 'Close other runtime instances.' }
    $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16.ps1') -Package PresentMon -LocalFile $PresentMon
    $watch = Join-Path $PSScriptRoot 'Watch-Patrick-Test16.ps1'
    $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $watch + '"'),
        '-RuntimeRoot',('"' + $runtime + '"'),'-Session',('"' + $session + '"'),
        '-PresentMon',('"' + $PresentMon + '"'),'-Seconds',[string]$Seconds)
    $worker = Start-Process powershell.exe -ArgumentList $arguments -PassThru
    try {
        & $launch @params
    } finally {
        Get-Process -Name vodka -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') } | Wait-Process -ErrorAction SilentlyContinue
        if (!$worker.WaitForExit(15000)) {
            Write-Warning 'Capture helper has not finished. Use Collect once its window closes.'
        } else {
            if ($worker.ExitCode -ne 0) { Write-Warning 'Capture helper ended abnormally; retaining available logs.' }
            & (Join-Path $PSScriptRoot 'Test16.ps1') Collect
        }
        $worker.Dispose()
    }
    return
}
if ($Action -ne 'Run' -or $ManualCapture) {
    & $launch @params
    return
}

# Arm before the blocking launcher. Use a private ETW session so cleanup
# cannot stop another application's capture.
$trace = 'Patrick16-' + [guid]::NewGuid().ToString('N')
$diag = Join-Path $runtime 'presentmon-stderr.txt'
$pm = $null
$ready = $false
$finished = $false
$forced = $false
$PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16.ps1') -Package PresentMon -LocalFile $PresentMon
@('Automatic=True','Route=False',"Session=$trace","CaptureStartUTC=$([datetime]::UtcNow.ToString('o'))") | Set-Content $clock
try {
    $pm = Start-Process -FilePath $PresentMon -ArgumentList @(
        '--process_name','vodka.exe','--output_file',('"' + $csv + '"'),
        '--session_name',$trace,'--no_console_stats','--terminate_on_proc_exit'
    ) -NoNewWindow -PassThru -RedirectStandardError $diag
    $timeout = [Diagnostics.Stopwatch]::StartNew()
    while (!$pm.HasExited -and $timeout.Elapsed.TotalSeconds -lt 15) {
        & "$env:SystemRoot\System32\logman.exe" query $trace -ets *> $null
        if ($LASTEXITCODE -eq 0) {
            Start-Sleep -Milliseconds 250
            $ready = !$pm.HasExited
            break
        }
        Start-Sleep -Milliseconds 150
    }
    if (!$ready) {
        throw "PresentMon did not start. Check $diag and try running PowerShell as administrator."
    }
    Write-Host 'PresentMon ready. Play normally and exit the game to save results.' -ForegroundColor Green
    $global:LASTEXITCODE = 0
    & $launch @params
    $finished = $true
} finally {
    # Also handle a launcher which returns with the staged child still running.
    if ($ready) {
        Get-Process -Name vodka -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') } | Wait-Process -ErrorAction SilentlyContinue
    }
    if ($pm) {
        if (!$pm.WaitForExit(3000)) {
            # Launch failed before a target appeared, or no exit event arrived.
            & $PresentMon --session_name $trace --terminate_existing_session | Out-Null
            if (!$pm.WaitForExit(7000)) {
                $forced = $true
                $pm.Kill()
            }
        }
        $pm.WaitForExit()
        "PresentMonExit=$($pm.ExitCode)" | Add-Content $clock
        if ($forced -or $pm.ExitCode -ne 0) { Write-Warning 'PresentMon stopped abnormally. Check the raw data.' }
        $pm.Dispose()
    }
    @("CaptureEndUTC=$([datetime]::UtcNow.ToString('o'))","Ready=$ready","LauncherCompleted=$finished","ForcedStop=$forced") | Add-Content $clock
    Write-Host 'Saving Test 16 results to the Desktop. Leave this window open until the ZIP is ready.'
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test16Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
}
