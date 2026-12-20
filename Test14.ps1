# One staged runtime for the warm-up, measured run and collection.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Warmup','Run','Capture','Collect')][string]$Action,
    [string]$Zip,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon,
    [switch]$Route,
    [switch]$Marked,
    [ValidateSet('Indoor','FreeRoam','Demanding')][string]$Scene,
    [ValidateRange(30,600)][int]$Seconds=120,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Indexed',
    [ValidateSet('Reserve','Async','AsyncFine','Tight','Ring12','Shared','Relief','Trace')][string]$Tuning = 'Reserve'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$homeDir = Join-Path $env:LOCALAPPDATA 'Patrick\Test14'
$pointer = Join-Path $homeDir 'current-runtime.txt'
if ($Action -eq 'Warmup') {
    $Zip = & (Join-Path $PSScriptRoot 'Get-Patrick-Test14.ps1') -Package Candidate -LocalFile $Zip
    $stageArgs = @{ Zip = $Zip }
    foreach ($version in @(13,12,11,10,9,8)) {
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
    & (Join-Path $PSScriptRoot 'Stage-Patrick-Test14.ps1') @stageArgs
    Set-Content -LiteralPath (Join-Path (Get-Content -LiteralPath $pointer -Raw).Trim() 'mesh-mode.txt') -Value $MeshMode -Encoding ASCII
}
if (-not (Test-Path -LiteralPath $pointer -PathType Leaf)) { throw 'Run Warmup first to stage Test 14.' }
$runtime = (Get-Content -LiteralPath $pointer -Raw).Trim()
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test14-v080-candidate'))) { throw 'Staged Test 14 runtime is missing.' }
$modeFile = Join-Path $runtime 'mesh-mode.txt'
if ((Test-Path -LiteralPath $modeFile) -and !$PSBoundParameters.ContainsKey('MeshMode')) { $MeshMode = (Get-Content -LiteralPath $modeFile -Raw).Trim() }
$clock = Join-Path $runtime 'capture-clock.txt'
$active = Join-Path $runtime 'active-profile.txt'
if ($Action -in @('Run','Warmup')) {
    Write-Host "Test 14 runtime: $runtime ($MeshMode / $Tuning)"
} elseif (Test-Path $active) { Get-Content $active | Write-Host }
$csv = Join-Path $runtime 'Patrick-Test14-PresentMon.csv'
$session = Join-Path $runtime 'SceneCaptures'
if ($Action -eq 'Collect') {
    if (Test-Path $session) {
        $output = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Patrick-Test14-Results-" + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
        if (Test-Path (Join-Path $session 'markers.csv')) {
            New-Item -ItemType Directory -Force $output | Out-Null
            Copy-Item (Join-Path $session '*.csv') $output
            & (Join-Path $PSScriptRoot 'Mark-Patrick-Test14.ps1') -Session $session -Split
            if (!(Get-ChildItem $session -Directory)) {
                Copy-Item (Join-Path $runtime 'logs') $output -Recurse -ErrorAction SilentlyContinue
                Copy-Item $active $output -ErrorAction SilentlyContinue
                Write-Warning 'No scored segments. Including available logs and marker history.'
            }
        }
        foreach ($part in (Get-ChildItem $session -Directory)) {
            $dest = Join-Path $output $part.Name
            & (Join-Path $PSScriptRoot 'Collect-Patrick-Test14Results.ps1') -RuntimeRoot $runtime -PresentMonCsv (Join-Path $part.FullName 'Patrick-Test14-PresentMon.csv') -SceneOutput $dest
        }
        Get-ChildItem $output -Recurse -Filter scene-summary.csv | ForEach-Object { Import-Csv $_.FullName } |
            Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $output 'all-scenes.csv')
        Compress-Archive -Path (Join-Path $output '*') -DestinationPath "$output.zip"
        Write-Host "Test 14 results saved to $output.zip" -ForegroundColor Green
        return
    }
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test14Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
    return
}
if ($Action -eq 'Capture') {
    if (-not $PresentMon) { $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test14.ps1') -Package PresentMon }
    $game = @(Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') })
    if ($game.Count -ne 1) { throw 'Start the staged game and enter the world before capturing.' }
    if (Test-Path -LiteralPath $csv) { throw 'A capture already exists. Collect it before starting another run.' }
    if ($Marked) {
        if ($Route -or $Scene -or (Test-Path $session)) { throw 'Use -Marked alone on a fresh Run.' }
        & (Join-Path $PSScriptRoot 'Mark-Patrick-Test14.ps1') -Session $session -PresentMon $PresentMon -GameId $game[0].Id -Seconds $Seconds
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
        $csv = Join-Path $part 'Patrick-Test14-PresentMon.csv'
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
if (Test-Path $session) {
    Move-Item -LiteralPath $session -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N')))
}
if (Test-Path -LiteralPath $csv) {
    Move-Item -LiteralPath $csv -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".csv"))
}
if (Test-Path $clock) { Move-Item $clock (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".txt")) }
@("Tuning=$Tuning","MeshMode=$MeshMode","LaunchUTC=$([datetime]::UtcNow.ToString('o'))") | Set-Content $active
& (Join-Path $PSScriptRoot 'Run-Patrick-Test14.ps1') -RuntimeRoot $runtime -GameExe $GameExe -MeshMode $MeshMode -Tuning $Tuning
