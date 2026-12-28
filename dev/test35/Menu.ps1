$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) {
    throw 'Test 35 build verification pending. Update the branch after the checks finish.'
}
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 35 -or $pin.commit -cnotmatch '\A[a-f0-9]{40}\z' -or $pin.cachePrefix -cne '3edca40b7952') {
    throw 'Unrecognized Test 35 build or shader cache identity.'
}
$prefix=$pin.commit.Substring(0,12)
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test30\Shared.ps1"
function Get-PatrickMenuState35 {
    Find-PatrickShared30 $pin.cachePrefix
}
while ($true) {
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 35    /    $prefix" -ForegroundColor Cyan
    Write-Host '  Patrick Unified    1920 x 1080 native    Experimental compute    Shared cache'
    Write-Host "  $(Get-PatrickMenuState35)"
    Write-Host ''
    Write-Host '  1   Check shared cache and prepare changed shaders'
    Write-Host '  2   Diagnostic    Automatic 3-way comparison + geometry replay'
    Write-Host '  3   Clean         Reduced compute and distant shadows'
    Write-Host '  4   Clean         Full effects reference'
    Write-Host ''
    Write-Host '  5   Recover an interrupted run'
    Write-Host '  6   Exit'
    Write-Host '  Options 2 and 3 can cause flicker or missing shadows. Option 4 restores full effects.' -ForegroundColor Yellow
    $action=(Read-Host '  Choose 1-6').Trim()
    try {
        if ($action -eq '6') { return }
        if ($action -eq '5') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -notin '2','3','4') { continue }
        Write-Host 'The first eight minutes record automatically. Repeat the same route in each drive.'
        Write-Host 'Press Ctrl+Shift+1 once at the checkpoint for three minutes. Ctrl+Shift+0 cancels.'
        if ($action -eq '2') {
            Write-Host 'Manual mode rotates full effects, reduced compute and combined every 10 seconds. Finish the drive and wait for the three low sensor tones.' -ForegroundColor Cyan
        } else {
            Write-Host 'The two rising tones signal the end of the manual drive.' -ForegroundColor Cyan
        }
        Write-Host 'Exit the game normally. Leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','4') -NoLocalReuse:($action -eq '4') -BrowserFallback
    } catch { Write-Warning $_.Exception.Message }
}
