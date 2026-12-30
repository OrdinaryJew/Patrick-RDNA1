$ErrorActionPreference='Stop'
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$root="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test11\Caches\$prefix-PatrickUnified"
$game=Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'
while ($true) {
    $ready=if (Test-Path -LiteralPath "$root\active.txt") { 'prepared' } else { 'preload required' }
    Write-Host ''
    Write-Host "  PATRICK    1.0.2   /   TEST 11   /   $prefix" -ForegroundColor Cyan
    Write-Host "  Patrick Unified     1920 x 1080 native     $ready"
    Write-Host ''
    Write-Host '  1   Prepare shaders locally'
    Write-Host '  2   Drive with PresentMon, GPU timings and AMD ADLX'
    Write-Host '  5   Repeat with detailed timing disabled'
    Write-Host '  6   Compare manual captures'
    Write-Host '  7   Preview Test 11 caches'
    Write-Host '  P   Automatic Radeon GPU Profiler trace (separate drive)'
    Write-Host '  G   Set game path for this session      Q   Quit'
    $action=Read-Host '  Choose'
    try {
        if ($action -eq 'Q') { return }
        if ($action -eq 'G') {
            $path=(Read-Host 'Full path to game_scarlett_master.exe').Trim('"')
            if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw 'File missing' }
            $game=$path
            continue
        }
        if ($action -eq '7') { & "$PSScriptRoot\Clear-Caches.ps1"; continue }
        if ($action -eq '6') { & "$PSScriptRoot\Compare.ps1"; continue }
        if ($action -eq 'P') { & "$PSScriptRoot\Profiler.ps1" -GameExe $game; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -GameExe $game -Preload; continue }
        if ($action -notin '2','5') { continue }
        Write-Host 'Automatic first 8 minutes. Ctrl+Shift+1 starts 3 minutes. Ctrl+Shift+0 cancels the manual segment.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        & "$PSScriptRoot\Start.ps1" -GameExe $game -Clean:($action -eq '5')
    } catch { Write-Warning $_.Exception.Message }
}
