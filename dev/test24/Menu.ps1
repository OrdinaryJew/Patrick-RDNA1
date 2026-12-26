$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json")) { throw 'Test 24 build verification pending. Update the branch after the checks finish.' }
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$root="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test24\Caches\$prefix-PatrickUnified"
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
            Assert-PlainPath "$local\patrick-preload.txt"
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
    Write-Host "  PATRICK    1.0.2    /    TEST 24    /    $prefix" -ForegroundColor Cyan
    Write-Host "  Patrick Unified    1920 x 1080 native    $state"
    Write-Host '  Patrick Assets    Static geometry trial    Live fallback'
    if ($ready -and $null -ne $count) {
        Write-Host "  Patrick Assets    $count files at preparation    Draw usage reported after the drive"
    }
    Write-Host ''
    Write-Host '  1   Prepare shaders and compile discovered geometry'
    if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test23") {
        Write-Host '      Verified migration removes Test 23, including its local run copies.' -ForegroundColor Yellow
    }
    Write-Host '  2   Diagnostic drive    Survey geometry and GPU compute'
    Write-Host '  3   Clean drive         Static geometry on'
    Write-Host '  4   AMD Profile         5-minute telemetry without RGP'
    Write-Host ''
    Write-Host '  5   Recover an interrupted run'
    Write-Host '  6   Clean drive         Static geometry off, keep prepared layouts'
    Write-Host '  7   Guided capture      Road, guardrail and reference views'
    Write-Host '  8   Exit'
    $action=(Read-Host '  Choose 1-8').Trim()
    try {
        if ($action -eq '8') { return }
        if ($action -eq '5') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -notin '2','3','4','6','7') { continue }
        if (!$ready) { Write-Warning 'Choose 1 to verify and prepare shaders first.'; continue }
        Write-Host 'After quitting the game, leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        Write-Host 'Automatic first 8 minutes. Ctrl+Shift+1 records 3 minutes. Ctrl+Shift+0 cancels.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        Write-Host 'Manual view markers    Ctrl+Shift+7 Road, 8 Guardrail, 9 Reference.'
        if ($action -eq '7') {
            Write-Host 'Park facing a road. Press Ctrl+Shift+G to start the 18-second guide.' -ForegroundColor Cyan
            Write-Host '1 high tone = road, 2 = guardrail, 3 = reference looking away. Hold each view for six seconds.'
            Write-Host 'A low tone confirms the marker. Stay still until the next cue. Ctrl+Shift+0 cancels the guide.'
            & "$PSScriptRoot\Start.ps1" -Guided
        } elseif ($action -eq '4') {
            Write-Host 'Keep driving through the three low tones after the manual drive. Wait for both recordings.'
            Write-Host 'AMD sensors and frame telemetry only. No Developer Panel or RGP snapshot.' -ForegroundColor Cyan
            & "$PSScriptRoot\Start.ps1" -AmdProfile
        } else {
            & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','6') -NoLocalReuse:($action -eq '6')
        }
    } catch { Write-Warning $_.Exception.Message }
}
