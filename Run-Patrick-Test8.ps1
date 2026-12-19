# Launch Patrick Test 8 with diagnostic telemetry only; no graphics settings are changed.
[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$GameExe = '',
    [ValidateSet('series-s','series-x')][string]$Console = 'series-s',
    [ValidateRange(0,1048576)][int]$StreamBudget = 0,
    [ValidateRange(0,1048576)][int]$CardBudget = 0,
    [switch]$GpuTiming
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$exe = Join-Path $RuntimeRoot 'vodka.exe'
$launcher = Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'
$marker = Join-Path $RuntimeRoot '.patrick-test8-v080-candidate'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Runtime missing: $exe" }
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw "Launcher missing: $launcher" }
if (-not (Test-Path -LiteralPath $marker -PathType Leaf) -or (Get-Content $marker -Raw).Trim() -ne 'supported') {
    throw 'Test 8 marker missing. Run Build-Patrick-Test8Runtime.ps1 first.'
}

$settingsRoot = Join-Path $RuntimeRoot 'data'
$settings = Get-ChildItem -LiteralPath $settingsRoot -Filter 'settings.ini' -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $settings) { throw 'settings.ini not found; no settings were changed.' }
$textureLines = @(Get-Content $settings.FullName | Where-Object { $_ -match '^\s*texture_detail\s*=' })
if ($textureLines.Count -ne 1 -or $textureLines[0] -notmatch '^\s*texture_detail\s*=\s*1 level down\s*$') {
    throw 'Test 8 requires the Test 6 baseline: exactly one texture_detail = 1 level down setting. No settings were changed.'
}

# Diagnostic toggles carried forward from the Test 6/7 profile and supported by the pinned runtime.
$envNames = @('LARP_ALIAS_SHARE','LARP_HOST_RAM_FLOOR_MB','LARP_NOTE_BUFFERS','LARP_CARD_TIMES','LARP_HITCH_MS','LARP_GPU_TIMING','LARP_TEXTURE_BIAS','LARP_HAIR_TILE_SHADOWS')
$values = @{
    LARP_ALIAS_SHARE='1'
    LARP_HOST_RAM_FLOOR_MB='768'
    LARP_NOTE_BUFFERS='1'
    LARP_CARD_TIMES='1'
    LARP_HITCH_MS='100'
    LARP_TEXTURE_BIAS='auto'
    LARP_HAIR_TILE_SHADOWS='on'
}
$old = @{}
foreach ($name in $envNames) { $old[$name] = [Environment]::GetEnvironmentVariable($name,'Process') }
try {
    foreach ($name in $envNames) {
        if ($name -eq 'LARP_GPU_TIMING') {
            [Environment]::SetEnvironmentVariable($name, $(if($GpuTiming){'1'}else{$null}), 'Process')
        } else {
            [Environment]::SetEnvironmentVariable($name,$values[$name],'Process')
        }
    }
    $logDir = Join-Path $RuntimeRoot 'logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $manifest = Join-Path $logDir "patrick-test8-profile-$stamp.txt"
    $gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Basic Display|Microsoft' } | Select-Object -First 1
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $computer = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    @(
        'Patrick Test 8 — render correctness and VRAM diagnostic profile'
        "StartedLocal=$((Get-Date).ToString('o'))"
        "RuntimeSHA256=$((Get-FileHash $exe -Algorithm SHA256).Hash)"
        "RuntimeBytes=$((Get-Item $exe).Length)"
        "BuildManifest=$(Join-Path $RuntimeRoot 'test8-runtime-build.txt')"
        "GPU=$($gpu.Name)"
        "Driver=$($gpu.DriverVersion)"
        "CPU=$($cpu.Name)"
        "OS=$([Environment]::OSVersion.VersionString)"
        "RAMBytes=$($computer.TotalPhysicalMemory)"
        "Console=$Console"
        "StreamBudgetMiB=$(if($StreamBudget){$StreamBudget}else{'automatic'})"
        "CardBudgetMiB=$(if($CardBudget){$CardBudget}else{'automatic'})"
        'ShadowMode=0'
        "SettingsPath=$($settings.FullName)"
        "SettingsSHA256=$((Get-FileHash $settings.FullName -Algorithm SHA256).Hash)"
        'Environment:'
    ) + @($envNames | ForEach-Object { "$_=$([Environment]::GetEnvironmentVariable($_,'Process'))" }) |
        Set-Content -LiteralPath $manifest -Encoding UTF8

    Write-Host 'Patrick Test 8 — Vodka 0.8.0 development candidate' -ForegroundColor Cyan
    Write-Host 'Series S; automatic memory budgets; full shadows; Test 6 settings retained.'
    Write-Host 'No quality-reducing pressure overrides or shader skips are enabled.'
    Write-Host "GPU timestamp timing: $(if($GpuTiming){'enabled (diagnostic overhead; use only for a separate timing run)'}else{'off for the primary performance run'})"
    Write-Host "Profile manifest: $manifest" -ForegroundColor Yellow
    $launchArgs = @{ Console=$Console; ShadowMode='0' }
    if ($GameExe) { $launchArgs.GameExe=$GameExe }
    if ($StreamBudget) { $launchArgs.StreamBudget=$StreamBudget }
    if ($CardBudget) { $launchArgs.CardBudget=$CardBudget }
    $exitCode=0
    try {
        & $launcher @launchArgs
        if ($null -ne $LASTEXITCODE) { $exitCode=$LASTEXITCODE }
    } finally {
        Add-Content -LiteralPath $manifest -Value @("FinishedLocal=$((Get-Date).ToString('o'))","ExitCode=$exitCode")
    }
    exit $exitCode
}
finally {
    foreach ($name in $envNames) { [Environment]::SetEnvironmentVariable($name,$old[$name],'Process') }
}
