# One staged runtime for the warm-up, measured run and collection.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateSet('Warmup','Run','Capture','Collect')][string]$Action,
    [string]$Zip,
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$PresentMon = "$env:USERPROFILE\Downloads\PresentMon-2.6.0-x64.exe"
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$homeDir = Join-Path $env:LOCALAPPDATA 'Patrick\Test8'
$pointer = Join-Path $homeDir 'current-runtime.txt'
if ($Action -eq 'Warmup') {
    if (-not $Zip) {
        $latest = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -Filter 'Patrick-Test8-Candidate-c1ac9d6b*.zip' -File |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) { throw 'Download the c1ac9d6b Test 8 ZIP first, or specify -Zip.' }
        $Zip = $latest.FullName
    }
    if ((Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash -ne 'b0be5d3d17540aa679d9e5d155b1ccee27bd8eb28e6fff110b700a3d8dfc470a') {
        throw 'Expected the verified c1ac9d6b Actions ZIP. Download it again without extracting or repacking.'
    }
    & (Join-Path $PSScriptRoot 'Stage-Patrick-Test8.ps1') -Zip $Zip
}
if (-not (Test-Path -LiteralPath $pointer -PathType Leaf)) { throw 'Run Warmup first to stage Test 8.' }
$runtime = (Get-Content -LiteralPath $pointer -Raw).Trim()
if (-not (Test-Path -LiteralPath (Join-Path $runtime '.patrick-test8-v080-candidate'))) { throw 'Staged Test 8 runtime is missing.' }
Write-Host "Test 8 runtime: $runtime"
$csv = Join-Path $runtime 'Patrick-Test8-PresentMon.csv'
if ($Action -eq 'Collect') {
    & (Join-Path $PSScriptRoot 'Collect-Patrick-Test8Results.ps1') -RuntimeRoot $runtime -PresentMonCsv $csv
    return
}
if ($Action -eq 'Capture') {
    if (-not (Test-Path -LiteralPath $PresentMon -PathType Leaf)) { throw 'Provide -PresentMon with the path to PresentMon.exe.' }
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
& (Join-Path $PSScriptRoot 'Run-Patrick-Test8.ps1') -RuntimeRoot $runtime -GameExe $GameExe
