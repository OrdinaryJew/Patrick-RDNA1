# One staged runtime for the warm-up, measured run and collection.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Warmup','Run','Capture','Collect')][string]$Action,
    [string]$Zip,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon,
    [switch]$Route,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Indexed',
    [ValidateSet('Core','Speed','NoWake','FirstFit','Fine','Trace','Async','Recompute')][string]$Tuning = 'Core'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$homeDir = Join-Path $env:LOCALAPPDATA 'Patrick\Test13'
$pointer = Join-Path $homeDir 'current-runtime.txt'
if ($Action -eq 'Warmup') {
    $Zip = & (Join-Path $PSScriptRoot 'Get-Patrick-Test13.ps1') -Package Candidate -LocalFile $Zip
    $stageArgs = @{ Zip = $Zip }
    foreach ($version in @(12,11,10,9,8)) {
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
    & (Join-Path $PSScriptRoot 'Stage-Patrick-Test13.ps1') @stageArgs
    Set-Content -LiteralPath (Join-Path (Get-Content -LiteralPath $pointer -Raw).Trim() 'mesh-mode.txt') -Value $MeshMode -Encoding ASCII
}
if (-not (Test-Path -LiteralPath $pointer -PathType Leaf)) { throw 'Run Warmup first to stage Test 13.' }
$runtime = (Get-Content -LiteralPath $pointer -Raw).Trim()
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test13-v080-candidate'))) { throw 'Staged Test 13 runtime is missing.' }
$modeFile = Join-Path $runtime 'mesh-mode.txt'
if ((Test-Path -LiteralPath $modeFile) -and !$PSBoundParameters.ContainsKey('MeshMode')) { $MeshMode = (Get-Content -LiteralPath $modeFile -Raw).Trim() }
$clock = Join-Path $runtime 'capture-clock.txt'
$active = Join-Path $runtime 'active-profile.txt'
if ($Action -in @('Run','Warmup')) {
    Write-Host "Test 13 runtime: $runtime ($MeshMode / $Tuning)"
} elseif (Test-Path $active) { Get-Content $active | Write-Host }
$csv = Join-Path $runtime 'Patrick-Test13-PresentMon.csv'
if ($Action -eq 'Collect') {
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test13Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
    return
}
if ($Action -eq 'Capture') {
    if (-not $PresentMon) { $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test13.ps1') -Package PresentMon }
    $game = @(Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') })
    if ($game.Count -ne 1) { throw 'Start the staged game and enter the world before capturing.' }
    if (Test-Path -LiteralPath $csv) { throw 'A capture already exists. Collect it before starting another run.' }
    $duration = if ($Route) { 360 } else { 600 }
    if ($Route) { Write-Host 'Follow the route by elapsed time. Indoor 0-120s, free roam 120-240s, demanding 240-360s.' }
    "CaptureStartUTC=$([datetime]::UtcNow.ToString('o'))" | Set-Content $clock
    @("Route=$($Route.IsPresent)","RequestedSeconds=$duration") | Add-Content $clock
    & $PresentMon --process_id $game[0].Id --output_file $csv --timed $duration --terminate_after_timed
    "CaptureEndUTC=$([datetime]::UtcNow.ToString('o'))" | Add-Content $clock
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $csv)) { throw 'PresentMon capture failed. Collect the runtime logs anyway.' }
    Write-Host "Capture complete: $csv"
    return
}
if (-not (Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw "Game missing: $GameExe. Use Run -GameExe with the correct path." }
if (Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') }) { throw 'Close the current game before relaunching.' }
if (Test-Path -LiteralPath $csv) {
    Move-Item -LiteralPath $csv -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".csv"))
}
if (Test-Path $clock) { Move-Item $clock (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".txt")) }
@("Tuning=$Tuning","MeshMode=$MeshMode","LaunchUTC=$([datetime]::UtcNow.ToString('o'))") | Set-Content $active
& (Join-Path $PSScriptRoot 'Run-Patrick-Test13.ps1') -RuntimeRoot $runtime -GameExe $GameExe -MeshMode $MeshMode -Tuning $Tuning
