[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Run','Collect')][string]$Action,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon,
    [switch]$ManualCapture,
    [switch]$SaveBenchmark,
    [Parameter(Mandatory=$true)][string]$InstalledRuntime,
    [Parameter(Mandatory=$true)][string]$ReleaseUserDataRoot,
    [ValidateSet('series-s','series-x')][string]$Console = 'series-s',
    [ValidateSet('borderless','windowed')][string]$DisplayMode,
    [ValidateRange(30,600)][int]$Seconds=300,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Indexed',
    [ValidateSet('Release','Reference','Reserve','Spill','Control','Performance','Trace')][string]$Tuning = 'Release'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$runtime = (Get-Item -LiteralPath $InstalledRuntime).FullName
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test16-v080-candidate'))) { throw 'Staged Test 16 runtime is missing.' }
if ($Action -eq 'Run') {
    $recordPath = Join-Path $PSScriptRoot 'test16-artifact.json'
    $buildPath = Join-Path $runtime 'test16-runtime-build.txt'
    if (!(Test-Path $recordPath) -or !(Test-Path $buildPath)) { throw 'No verified candidate installed. Reinstall Patrick from the published release.' }
    $record = Get-Content $recordPath -Raw | ConvertFrom-Json
    $manifest = Get-Content $buildPath -Raw
    $expectedPatch = (Get-FileHash (Join-Path $PSScriptRoot 'tools\patches\test16-release-headroom.txt') -Algorithm SHA256).Hash
    if ($manifest -notmatch "(?im)^ReleasePatchSHA256=$expectedPatch\s*$" -or
        $manifest -notmatch "(?im)^ExeSHA256=$($record.exe_sha256)\s*$") {
        throw 'Staged runtime is older than the pinned release candidate. Reinstall Patrick from the published release.'
    }
}

$modeFile = Join-Path $runtime 'mesh-mode.txt'
if ((Test-Path -LiteralPath $modeFile) -and !$PSBoundParameters.ContainsKey('MeshMode')) { $MeshMode = (Get-Content -LiteralPath $modeFile -Raw).Trim() }
$clock = Join-Path $runtime 'capture-clock.txt'
$active = Join-Path $runtime 'active-profile.txt'
if ($Action -eq 'Run') {
    Write-Host "Test 16 runtime: $runtime ($MeshMode / $Tuning)"
} elseif (Test-Path $active) { Get-Content $active | Write-Host }
$csv = Join-Path $runtime 'Patrick-Test16-PresentMon.csv'
$session = Join-Path $runtime 'SceneCaptures'
if ($Action -eq 'Collect') {
    if ((Test-Path $session) -and (Test-Path (Join-Path $session 'markers.csv'))) {
        $output = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16LogPath.ps1') -RuntimeRoot $runtime -ReleaseUserDataRoot $ReleaseUserDataRoot
        if (Test-Path (Join-Path $session 'markers.csv')) {
            New-Item -ItemType Directory -Force $output | Out-Null
            Copy-Item (Join-Path $session '*.csv') $output
            Copy-Item (Join-Path $session 'presentmon-stderr.txt') $output -ErrorAction SilentlyContinue
            Copy-Item (Join-Path $session 'capture-status.txt') $output -ErrorAction SilentlyContinue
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
            & (Join-Path $PSScriptRoot 'Collect-Patrick-Test16Results.ps1') -RuntimeRoot $runtime -PresentMonCsv (Join-Path $part.FullName 'Patrick-Test16-PresentMon.csv') -SceneOutput $dest -ReleaseUserDataRoot $ReleaseUserDataRoot
        }
        Get-ChildItem $output -Recurse -Filter scene-summary.csv | ForEach-Object { Import-Csv $_.FullName } |
            Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $output 'all-scenes.csv')
        Compress-Archive -Path (Join-Path $output '*') -DestinationPath "$output.zip"
        Write-Host "Patrick log saved to $output.zip" -ForegroundColor Green
        return
    }
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test16Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv -ReleaseUserDataRoot $ReleaseUserDataRoot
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
$params = @{RuntimeRoot=$runtime; GameExe=$GameExe; MeshMode=$MeshMode; Tuning=$Tuning; Console=$Console}
if ($ReleaseUserDataRoot) { $params.ReleaseUserDataRoot=$ReleaseUserDataRoot }
if ($DisplayMode) { $params.DisplayMode=$DisplayMode }
if ($SaveBenchmark -and $ManualCapture) { throw 'Select automatic capture or ManualCapture, not both.' }
if ($Action -eq 'Run' -and !$ManualCapture) {
    if (Get-Process -Name vodka -ErrorAction SilentlyContinue) { throw 'Close other runtime instances.' }
    $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test16.ps1') -Package PresentMon -LocalFile $PresentMon
    $watch = Join-Path $PSScriptRoot 'Watch-Patrick-Test16.ps1'
    $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $watch + '"'),
        '-RuntimeRoot',('"' + $runtime + '"'),'-Session',('"' + $session + '"'),
        '-PresentMon',('"' + $PresentMon + '"'),'-Seconds',[string]$Seconds)
    $worker = Start-Process powershell.exe -ArgumentList $arguments -PassThru
    try {
        $ready = Join-Path $session 'capture-ready.txt'
        $timer=[Diagnostics.Stopwatch]::StartNew()
        while (!(Test-Path $ready) -and !$worker.HasExited -and $timer.Elapsed.TotalSeconds -lt 25) { Start-Sleep -Milliseconds 100 }
        if (!(Test-Path $ready) -or $worker.HasExited) { throw 'PresentMon helper failed to arm; game was not launched.' }
        & $launch @params
    } finally {
        Get-Process -Name vodka -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') } | Wait-Process -ErrorAction SilentlyContinue
        if (!$worker.HasExited -and (Test-Path $session)) { Set-Content (Join-Path $session 'capture-stop.txt') 'Stop' }
        if (!$worker.WaitForExit(15000)) {
            Write-Warning 'Capture helper has not finished. Use Collect once its window closes.'
        } else {
            if ($worker.ExitCode -ne 0) { Write-Warning 'Capture helper ended abnormally; retaining available logs.' }
            & (Join-Path $PSScriptRoot 'Test16.ps1') Collect -InstalledRuntime $InstalledRuntime -ReleaseUserDataRoot $ReleaseUserDataRoot
        }
        $worker.Dispose()
    }
    return
}
if ($Action -ne 'Run' -or $ManualCapture) {
    & $launch @params
    return
}
