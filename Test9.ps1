# One staged runtime for the warm-up, measured run and collection.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Warmup','Run','Capture','Collect')][string]$Action,
    [string]$Zip,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon,
    [ValidateSet('Standard','Indexed')][string]$MeshMode = 'Standard'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$homeDir = Join-Path $env:LOCALAPPDATA 'Patrick\Test9'
$pointer = Join-Path $homeDir 'current-runtime.txt'
if ($Action -eq 'Warmup') {
    $Zip = & (Join-Path $PSScriptRoot 'Get-Patrick-Test9.ps1') -Package Candidate -LocalFile $Zip
    $prior = Join-Path $env:LOCALAPPDATA 'Patrick\Test8\current-runtime.txt'
    $stageArgs = @{ Zip = $Zip }
    if (Test-Path -LiteralPath $prior -PathType Leaf) {
        $old = (Get-Content -LiteralPath $prior -Raw).Trim()
        if ($old -and (Test-Path -LiteralPath (Join-Path $old '.patrick-test8-v080-candidate')) -and
            (Test-Path -LiteralPath (Join-Path $old 'Launch-LARP-NoMesh.ps1'))) { $stageArgs.Baseline = $old }
    }
    & (Join-Path $PSScriptRoot 'Stage-Patrick-Test9.ps1') @stageArgs
    Set-Content -LiteralPath (Join-Path (Get-Content -LiteralPath $pointer -Raw).Trim() 'mesh-mode.txt') -Value $MeshMode -Encoding ASCII
}
if (-not (Test-Path -LiteralPath $pointer -PathType Leaf)) { throw 'Run Warmup first to stage Test 9.' }
$runtime = (Get-Content -LiteralPath $pointer -Raw).Trim()
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test9-v080-candidate'))) { throw 'Staged Test 9 runtime is missing.' }
$modeFile = Join-Path $runtime 'mesh-mode.txt'
if (Test-Path -LiteralPath $modeFile) { $MeshMode = (Get-Content -LiteralPath $modeFile -Raw).Trim() }
Write-Host "Test 9 runtime: $runtime ($MeshMode)"
$csv = Join-Path $runtime 'Patrick-Test9-PresentMon.csv'
if ($Action -eq 'Collect') {
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test9Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
    return
}
if ($Action -eq 'Capture') {
    if (-not $PresentMon) { $PresentMon = & (Join-Path $PSScriptRoot 'Get-Patrick-Test9.ps1') -Package PresentMon }
    $game = @(Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $runtime 'vodka.exe') })
    if ($game.Count -ne 1) { throw 'Start the staged game and enter the world before capturing.' }
    if (Test-Path -LiteralPath $csv) { throw 'A capture already exists. Collect it before starting another run.' }
    & $PresentMon --process_id $game[0].Id --output_file $csv --timed 600 --terminate_after_timed
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $csv)) { throw 'PresentMon capture failed. Collect the runtime logs anyway.' }
    Write-Host "Capture complete: $csv"
    return
}
if (-not (Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw "Game missing: $GameExe. Use Run -GameExe with the correct path." }
if (Test-Path -LiteralPath $csv) {
    Move-Item -LiteralPath $csv -Destination (Join-Path $runtime ("Previous-" + [guid]::NewGuid().ToString('N') + ".csv"))
}
& (Join-Path $PSScriptRoot 'Run-Patrick-Test9.ps1') -RuntimeRoot $runtime -GameExe $GameExe -MeshMode $MeshMode
