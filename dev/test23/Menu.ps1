$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json")) { throw 'Test 23 build verification pending. Update the branch after the checks finish.' }
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$root="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test23\Caches\$prefix-PatrickUnified"
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
while ($true) {
    $local=$null
    $ready=$false
    $count=$null
    $state='Preload required'
    try {
        $local=Get-PatrickGeneration $root
        if ($local) {
            $record=Get-Content -LiteralPath "$local\patrick-preload.txt"
            $ready=$record -contains 'ExitCode=0'
            if ($ready) {
                # No recursive layout enumeration on a menu refresh.
                $receipt="$local\patrick-cache17.txt"
                Assert-PlainPath $receipt
                if (Test-Path -LiteralPath $receipt -PathType Leaf) {
                    foreach ($line in (Get-Content -LiteralPath $receipt)) {
                        if ($line -cmatch '^FinalLayouts=(\d{1,10})$') { $count=[long]$Matches[1] }
                    }
                }
                Assert-PlainPath "$local\patrick-index17.txt"
                $ready=[IO.File]::Exists("$local\patrick-index17.txt")
                $state=if (!$ready) { 'Choose 1 to repair inventory' } elseif ($record -match ' (failed|driver_failed|deferred|skipped|mesh_skipped)=[1-9]') {
                    'Preload finished with skips'
                } else { 'Prepared' }
            }
        }
    } catch {
        $ready=$false
        $state='Cache check required'
        Write-Warning $_.Exception.Message
    }
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 23    /    $prefix" -ForegroundColor Cyan
    Write-Host "  Patrick Unified    1920 x 1080 native    $state"
    Write-Host '  Local triangle patterns    Shared dispatches    Live vertex checks'
    if ($ready -and $null -ne $count) {
        Write-Host "  Patrick Assets    $count files at preparation    Draw usage reported after the drive"
    }
    Write-Host ''
    Write-Host '  1   Prepare shaders    Migrate and catalog compatible pairs'
    if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test22") {
        Write-Host '      Verified migration removes Test 22, including its local run copies.' -ForegroundColor Yellow
    }
    if ($ready -and $local) {
        $learned=Join-Path $local 'patrick-patterns23.bin'
        if ([IO.File]::Exists($learned)) {
            Write-Host '      Local patterns found. Each launch validates the library and checks live triangles.' -ForegroundColor Green
        } else { Write-Host '      Start with 2 to learn triangle patterns for the next drive.' }
    }
    Write-Host '  2   Diagnostic drive    Learn patterns and survey live geometry'
    Write-Host '  3   Clean drive         Use learned patterns and shared work'
    Write-Host '  4   AMD Profile         5-minute telemetry without RGP'
    Write-Host ''
    Write-Host '  5   Recover an interrupted run'
    Write-Host '  6   Clean drive         Local reuse OFF, keep prepared layouts'
    Write-Host '  7   Clean drive         Triangle reuse ON'
    Write-Host '  8   Exit'
    Write-Host '  9   Optional AMD Profile with RGP snapshot    Can cause a GPU hang' -ForegroundColor Yellow
    $action=(Read-Host '  Choose 1-9').Trim()
    try {
        if ($action -eq '8') { return }
        if ($action -eq '5') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -notin '2','3','4','6','7','9') { continue }
        if (!$ready) { Write-Warning 'Choose 1 to verify and prepare shaders first.'; continue }
        if ($action -eq '7' -and $null -ne $count -and !$count) { Write-Warning 'Prepare generated assets with option 1 first.'; continue }
        Write-Host 'After quitting the game, leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        Write-Host 'Automatic first 8 minutes. Ctrl+Shift+1 records 3 minutes. Ctrl+Shift+0 cancels.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        if ($action -eq '2') { Write-Host 'After the drive hold each view for 4 seconds. Mark it with Ctrl+Shift+7 Road, 8 Guardrail, 9 Reference.' }
        if ($action -in '4','9') {
            Write-Host 'Keep driving through the three low tones after the manual drive. Wait for both recordings.'
            if ($action -eq '9') {
                $cli=& "$PSScriptRoot\..\test12\Find-Profiler.ps1"
                Write-Host 'Opt-in RGP and hardware breadcrumbs. The raw trace can include local data.' -ForegroundColor Yellow
                & "$PSScriptRoot\Start.ps1" -RgpCli $cli
            } else {
                Write-Host 'AMD sensors and frame telemetry only. No Developer Panel or RGP snapshot.' -ForegroundColor Cyan
                & "$PSScriptRoot\Start.ps1" -AmdProfile
            }
        } else {
            & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','6','7') -Topology:($action -eq '7') -NoLocalReuse:($action -eq '6')
        }
    } catch { Write-Warning $_.Exception.Message }
}
