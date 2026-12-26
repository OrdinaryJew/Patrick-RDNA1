$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) {
    throw 'Test 27 build verification pending. Update the branch after the checks finish.'
}
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 27 -or $pin.commit -cnotmatch '\A[a-f0-9]{40}\z' -or $pin.cachePrefix -cne '3edca40b7952') {
    throw 'Unrecognized Test 27 build or shader cache identity.'
}
$prefix=$pin.commit.Substring(0,12)
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
function Get-PatrickMenuState27 {
    # An inventory hint only. The launch mutex protects the actual selection
    # after matching the game, shader ABI, graphics adapter and driver.
    foreach ($owner in 24,25,26,27) {
        $root=Join-Path (Get-TestCacheRoot $owner) "$($pin.cachePrefix)-PatrickUnified"
        try {
            $cache=Get-PatrickGeneration $root
            if (!$cache) { continue }
            $index=Join-Path $cache 'patrick-index17.txt'
            Assert-PlainPath $index
            if (![IO.File]::Exists($index)) { continue }
            $record=Join-Path $cache 'patrick-preload.txt'
            if ([IO.FileInfo]::new($record).Length -gt 8MB -or
                !(Select-String -LiteralPath $record -Pattern '^ExitCode=0$' -Quiet)) { continue }
            return "Test $owner inventory found. Compatibility checked on launch."
        } catch { Write-Warning $_.Exception.Message }
    }
    return 'Choose 1 to prepare the cache.'
}
while ($true) {
    Write-Host ''
    Write-Host "  PATRICK    1.0.2    /    TEST 27    /    $prefix" -ForegroundColor Cyan
    Write-Host '  Patrick Unified    1920 x 1080 native    Direct vertex trial    Pre-transform capture'
    Write-Host "  $(Get-PatrickMenuState27)"
    Write-Host ''
    Write-Host '  1   Prepare shaders and apply discoveries'
    Write-Host '  2   Diagnostic drive    Automatic discovery, GPU timing and optional AMD sensors'
    Write-Host '  3   Clean drive         Direct vertex path and local geometry on'
    Write-Host '  4   Clean drive         Direct vertex path, local bank and gates off'
    Write-Host ''
    Write-Host '  5   Recover an interrupted run'
    Write-Host '  6   Exit'
    $action=(Read-Host '  Choose 1-6').Trim()
    try {
        if ($action -eq '6') { return }
        if ($action -eq '5') { & "$PSScriptRoot\Recover.ps1"; continue }
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -Preload -BrowserFallback; continue }
        if ($action -notin '2','3','4') { continue }
        Write-Host 'The first eight minutes record automatically. Repeat the same route in each drive.'
        Write-Host 'Press Ctrl+Shift+1 once at the checkpoint for three minutes. Ctrl+Shift+0 cancels.'
        if ($action -eq '2') {
            Write-Host 'Geometry discovery is automatic. Keep driving until the three low tones finish the five-minute diagnostic window.' -ForegroundColor Cyan
        } else {
            Write-Host 'The two rising tones signal the end of the manual drive.' -ForegroundColor Cyan
        }
        Write-Host 'Exit the game normally. Leave both windows open until the Desktop ZIP is ready.' -ForegroundColor Yellow
        & "$PSScriptRoot\Start.ps1" -Clean:($action -in '3','4') -NoLocalReuse:($action -eq '4') -BrowserFallback
    } catch { Write-Warning $_.Exception.Message }
}
