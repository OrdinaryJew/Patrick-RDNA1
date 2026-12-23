$ErrorActionPreference='Stop'
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$root="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test12\Caches\$prefix-PatrickUnified"
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
while ($true) {
    $ready=$false
    try { $ready=[bool](Get-PatrickGeneration $root) } catch { Write-Warning $_.Exception.Message }
    $state=if ($ready) { 'Prepared' } else { 'Preload required' }
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 12    /    $prefix" -ForegroundColor Cyan
    Write-Host "  Patrick Unified    1920 x 1080 native    $state"
    Write-Host ''
    Write-Host '  1   Prepare shaders'
    Write-Host '  2   Diagnostic drive    GPU timing + AMD sensors'
    Write-Host '  3   Clean drive         Performance check'
    Write-Host '  4   AMD Profile         Automatic GPU trace'
    Write-Host ''
    Write-Host '  5   Delete Test 12 shader caches'
    Write-Host '  6   Exit'
    $action=(Read-Host '  Choose 1-6').Trim()
    try {
        if ($action -eq '6') { return }
        if ($action -eq '5') { & "$PSScriptRoot\Clear-Caches.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload; continue }
        if ($action -notin '2','3','4') { continue }
        if (!$ready) { Write-Warning 'Choose 1 to prepare shaders first.'; continue }
        Write-Host 'Automatic first 8 minutes. Ctrl+Shift+1 records 3 minutes. Ctrl+Shift+0 cancels.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        if ($action -eq '4') {
            $cli=& "$PSScriptRoot\Find-Profiler.ps1"
            Write-Host "AMD Profile uses $cli" -ForegroundColor Cyan
            Write-Host 'Frame 4750. The AMD Profile ZIP includes the raw GPU trace. Review before sharing.'
            & "$PSScriptRoot\Start.ps1" -RgpCli $cli -RgpFrame 4750
        } else {
            & "$PSScriptRoot\Start.ps1" -Clean:($action -eq '3')
        }
    } catch { Write-Warning $_.Exception.Message }
}
