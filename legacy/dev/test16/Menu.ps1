$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json")) { throw 'Test 16 build verification pending. Update the branch after the checks finish.' }
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$root="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test16\Caches\$prefix-PatrickUnified"
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
while ($true) {
    $local=$null
    $ready=$false
    $state='Preload required'
    try {
        $local=Get-PatrickGeneration $root
        if ($local) {
            $record=Get-Content -LiteralPath "$local\patrick-preload.txt"
            $ready=$record -contains 'ExitCode=0'
            if ($ready) {
                $state=if ($record -match ' (failed|driver_failed|deferred|skipped|mesh_skipped)=[1-9]') {
                    'Preload finished with skips'
                } else { 'Prepared' }
            }
        }
    } catch { Write-Warning $_.Exception.Message }
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 16    /    $prefix" -ForegroundColor Cyan
    Write-Host "  Patrick Unified    1920 x 1080 native    $state"
    Write-Host ''
    if ($ready) {
        $layouts=Join-Path $local 'PatrickLayouts16'
        Assert-PlainPath $layouts
        $count=if (Test-Path -LiteralPath $layouts -PathType Container) { @(Get-PlainFiles $layouts).Count } else { 0 }
        Write-Host "  Local asset files (including indexed shaders)    $count"
    }
    Write-Host '  1   Prepare shaders and generate compatible mesh layouts'
    Write-Host '  2   Diagnostic drive    GPU timing + AMD sensors'
    Write-Host '  3   Clean drive         Performance check'
    Write-Host '  4   AMD Profile         Automatic GPU trace'
    Write-Host ''
    Write-Host '  5   Delete Test 16 shader and layout caches'
    Write-Host '  6   Recover an interrupted run'
    Write-Host '  7   Exit'
    Write-Host '  8   Optional Clean drive with generated assets disabled'
    Write-Host '  9   Delete only active Test 16 generated assets'
    $action=(Read-Host '  Choose 1-9').Trim()
    try {
        if ($action -eq '7') { return }
        if ($action -eq '6') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '5') { & "$PSScriptRoot\..\test12\Clear-Caches.ps1" -Generation 16; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -eq '9') { & "$PSScriptRoot\Clear-Layouts.ps1"; continue }
        if ($action -notin '2','3','4','8') { continue }
        if (!$ready) { Write-Warning 'Choose 1 to prepare shaders first.'; continue }
        Write-Host 'After quitting the game, leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        Write-Host 'Automatic first 8 minutes. Ctrl+Shift+1 records 3 minutes. Ctrl+Shift+0 cancels.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        if ($action -eq '4') {
            $cli=& "$PSScriptRoot\..\test12\Find-Profiler.ps1"
            Write-Host "AMD Profile uses $cli" -ForegroundColor Cyan
            Write-Host 'Frame 4750. The AMD Profile ZIP includes the raw GPU trace. Review before sharing.'
            & "$PSScriptRoot\Start.ps1" -RgpCli $cli -RgpFrame 4750
        } else {
            & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','8') -NoLayouts:($action -eq '8')
        }
    } catch { Write-Warning $_.Exception.Message }
}
