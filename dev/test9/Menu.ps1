$ErrorActionPreference='Stop'
$profiles='PatrickFlow','PatrickTile','PatrickBoost'
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$prefix=$pin.commit.Substring(0,12)
$cache=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test9\Caches'
$game=Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'
while ($true) {
    Write-Host "`n  PATRICK    1.0.2    /    TEST 9    /    $prefix" -ForegroundColor Cyan
    Write-Host '  Patrick Mesh + Patrick Render    |    Native 1920 x 1080'
    Write-Host "`n  1   Prepare shaders for all profiles"
    for ($i=0; $i -lt $profiles.Count; $i++) {
        $name=$profiles[$i]
        $record="$cache\$prefix-$name\active.txt"
        $status=if (Test-Path -LiteralPath $record) { 'prepared' } else { 'prepare first' }
        Write-Host ('  {0}   Drive with {1,-13}    {2}' -f ($i+2),$name,$status)
    }
    Write-Host '  5   Repeat a drive without GPU timestamps or Windows sampler'
    Write-Host '  6   Compare manual captures on Desktop'
    Write-Host '  7   Preview Test 9 caches'
    Write-Host '  8   Prepare one profile'
    Write-Host "  G   Set game path for this session    Q   Quit`n"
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
        if ($action -eq '1') { & "$PSScriptRoot\Start.ps1" -GameExe $game -PreloadAll; continue }
        if ($action -notmatch '^[23458]$') { continue }
        $pick=if ($action -in '5','8') { Read-Host 'Select 2 Flow, 3 Tile or 4 Boost' } else { $action }
        if ($pick -notmatch '^[234]$') { continue }
        $trial=$profiles[([int]$pick-2)]
        if ($action -eq '8') { & "$PSScriptRoot\Start.ps1" -GameExe $game -Trial $trial -Preload; continue }
        Write-Host 'First 8 min automatic. At the checkpoint use Ctrl+Shift+1 to start 5 min, Ctrl+Shift+0 to cancel.'
        Write-Host 'Ctrl+Shift plus 2 Focus, 3 Lighting, 4 Shadow, 5 Geometry, 6 Stutter.'
        & "$PSScriptRoot\Start.ps1" -GameExe $game -Trial $trial -Clean:($action -eq '5')
    } catch { Write-Warning $_.Exception.Message }
}
