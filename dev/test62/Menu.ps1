$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) {
    throw 'Test 62 build verification pending. Update the branch after the checks finish.'
}
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 62 -or $pin.commit -cnotmatch '\A[a-f0-9]{40}\z' -or $pin.cachePrefix -cne '3edca40b7952') {
    throw 'Unrecognized Test 62 build or shader cache identity.'
}
$prefix=$pin.commit.Substring(0,12)
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test30\Shared.ps1"
function Get-PatrickMenuState62 {
    Find-PatrickShared30 $pin.cachePrefix
}
while ($true) {
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 62    /    $prefix" -ForegroundColor Cyan
    Write-Host '  Patrick Unified   Series S   1080p   Frame generation off   Shared cache'
    Write-Host "  $(Get-PatrickMenuState62)"
    Write-Host ''
    Write-Host '  1   Prepare       Verify FSR and prepare the shared shader cache'
    Write-Host '  2   Diagnostic    FSR Quality   Assets, depth and scene checks'
    Write-Host '  3   Clean         FSR Quality   Frame rate and pacing'
    Write-Host ''
    Write-Host '  4   Recover an interrupted run'
    Write-Host '  5   Exit'
    Write-Host ''
    Write-Host '  6   Diagnostic    Native 1080p control'
    Write-Host '  7   Clean         Native 1080p control'
    Write-Host '  8   Larp-Navi     Measure a drive while Larp-Navi is running'
    Write-Host '  Run 1 once, then 2 for geometry and 3 for performance.' -ForegroundColor Cyan
    $action=(Read-Host '  Choose 1-8').Trim()
    try {
        if ($action -eq '5') { return }
        if ($action -eq '8') { & "$PSScriptRoot\NaviReference.ps1"; continue }
        if ($action -eq '4') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -notin '2','3','6','7') { continue }
        Write-Host 'The first eight minutes record automatically. Use the usual save, checkpoint and route.'
        Write-Host 'Press Ctrl+Shift+1 once at the checkpoint for three minutes. Ctrl+Shift+0 cancels.'
        if ($action -in '2','6') {
            Write-Host 'Finish the drive and wait for the three low sensor tones.' -ForegroundColor Cyan
        } else {
            Write-Host 'The two rising tones signal the end of the manual drive.' -ForegroundColor Cyan
        }
        Write-Host 'Exit the game normally. Leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','7') -Native:($action -in '6','7') -BrowserFallback
    } catch { Write-Warning $_.Exception.Message }
}
