[CmdletBinding()]
param([switch]$Check)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Test.ps1"
$repo = Split-Path -Parent $PSScriptRoot
$navi = Get-Content -LiteralPath "$repo\engine\navi.json" -Raw | ConvertFrom-Json
if ($Check) { return }
$buildPath = "$repo\launcher\build.json"
if (![IO.File]::Exists($buildPath)) { throw 'This checkout has no verified Test 1 package yet. Update after Windows validation.' }
$build = Get-Content -LiteralPath $buildPath -Raw | ConvertFrom-Json
$root = New-PatrickFolder "$env:LOCALAPPDATA\Patrick\Prerelease-1.0.3\Test1"
$desktop = [Environment]::GetFolderPath('Desktop')
$game = Join-Path $desktop 'GTA VI Game Files\game_scarlett_master.exe'
$save = Find-PatrickSave $env:LOCALAPPDATA
if (!$save) { $save = "$env:LOCALAPPDATA\1.0.2\UserData\Navi\data\7952987A" }
$paths = Join-Path $root 'paths.json'
Assert-PlainPath $paths
if ([IO.File]::Exists($paths)) {
    $saved = [IO.File]::ReadAllText($paths) | ConvertFrom-Json
    $game = $saved.Game
    if ($saved.Profile) { $save = $saved.Profile }
}
function Read-PatrickPath([string]$Label,[string]$Default) {
    Write-Host "$Label  $Default"
    $answer = (Read-Host 'Paste a path, or press Enter to keep it').Trim().Trim('"').Trim("'")
    if (!$answer) { return $Default }
    return (Get-Item -LiteralPath $answer).FullName
}
$hasSave = Test-PatrickSave $save
$scale = 'Native'
$shared = $null
$mutex = [Threading.Mutex]::new($false,'Local\Patrick103SharedV1')
$owner = $false
try {
    try { $owner = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owner = $true }
    if (!$owner) { throw 'A Patrick Test 1 launcher is already open.' }
    $shared = Open-PatrickSharedCache $root $navi
    while ($true) {
        Write-Host ''
        Write-Host '  PATRICK    /    RDNA1                              1.0.3   TEST 1' -ForegroundColor Cyan
        Write-Host "  Patrick runtime    $($build.commit.Substring(0,12))    Radeon RX 5000"
        Write-Host "  Series S    1920 x 1080    FSR $scale    FG off    Borderless"
        Show-PatrickSharedCache $shared $build $scale
        Write-Host ''
        Write-Host '  1   Prepare         Verify the runtime, graphics libraries and recorder'
        Write-Host '  2   Diagnostic      Record lighting, mesh and SharedCache diagnostics'
        Write-Host '  3   Clean           Measure the same drive with sampling off'
        Write-Host '  4   Recover         Finish reports for interrupted drives'
        Write-Host '  5   Folders         Choose game and source save'
        Write-Host '  6   Preload         Check and warm Patrick shaders and pipelines'
        Write-Host '  7   FSR scale       Toggle Native or Quality for this session'
        Write-Host '  8   External test    Record an already running standalone larp.exe'
        Write-Host '  0   Exit'
        if (![IO.File]::Exists($game)) { Write-Host '  Choose 5 to locate the game folder.' -ForegroundColor Yellow }
        if (!$hasSave) { Write-Host '  Choose 5 to locate your save before driving. Preload works without a save.' -ForegroundColor Yellow }
        $choice = Read-Host '  Choose'
        if ($choice -in '0','q') { break }
        try {
            if ($choice -eq '7') {
                $scale = if ($scale -eq 'Native') { 'Quality' } else { 'Native' }
                continue
            }
            if ($choice -eq '5') {
                $newGame = Read-PatrickPath 'Game folder or executable' $game
                if ([IO.Directory]::Exists($newGame)) { $newGame = Join-Path $newGame game_scarlett_master.exe }
                if (![IO.File]::Exists($newGame) -or [IO.Path]::GetFileName($newGame) -ne 'game_scarlett_master.exe') { throw 'Game executable missing.' }
                $newSave = Read-PatrickPath 'Source profile with storage or saves (optional for Preload)' $save
                if ([IO.Directory]::Exists("$newSave\data\7952987A")) { $newSave = Join-Path $newSave 'data\7952987A' }
                $valid = Test-PatrickSave $newSave
                if (!$valid -and $newSave -ne $save) { throw 'Choose a profile with nonempty storage or saves.' }
                $chosen = if ($valid) { $newSave } else { $null }
                Write-PatrickState $paths @{Game=$newGame;Profile=$chosen}
                $hasSave = $valid
                $game = $newGame
                $save = $newSave
                continue
            }
            if (Get-Process -Name PatrickRuntime -ErrorAction SilentlyContinue) { throw 'Exit the running Patrick session before continuing.' }
            if ($choice -eq '4') {
                Restore-PatrickReports $root $desktop $shared.Static
                continue
            }
            if ($choice -eq '8') {
                Invoke-PatrickComparison $root $desktop
                continue
            }
            $mode = @{'1'='Prepare';'2'='Diagnostic';'3'='Clean';'6'='Warm'}[$choice]
            if (!$mode) { continue }
            if ($mode -in 'Diagnostic','Clean' -and !(Test-PatrickSave $save)) {
                $hasSave = $false
                throw 'Choose a nonempty save profile with option 5 before driving.'
            }
            if ($mode -in 'Diagnostic','Clean' -and (Get-Process 'obs64','obs32' -ErrorAction SilentlyContinue)) {
                Write-Warning 'OBS is running. Close it for a comparable measurement.'
            }
            Invoke-PatrickTest -Mode $mode -Root $root -Desktop $desktop -GameExe $game -Save $save -Build $build -Navi $navi -Shared $shared -Scale $scale
        } catch {
            Write-Host $_.Exception.Message -ForegroundColor Yellow
            Write-Host $_.InvocationInfo.PositionMessage -ForegroundColor DarkGray
        }
    }
} finally {
    if ($shared) { $shared.Lease.Dispose() }
    if ($owner) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
