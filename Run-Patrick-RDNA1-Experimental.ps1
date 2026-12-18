[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$GameExe = '',
    [ValidateSet('series-s', 'series-x')]
    [string]$Console = 'series-s',
    # Default to the upstream automatic stream budget; pass a positive value only for controlled tests.
    [ValidateRange(0, 1048576)]
    [int]$StreamBudget = 0,
    [ValidateRange(0, 1048576)]
    [int]$CardBudget = 0,
    # Requires the Patrick Test 6 runtime build; 0 preserves the pinned v0.8.8 policy.
    [ValidateRange(0, 25)]
    [int]$StreamPressureMarginPct = 0,
    [switch]$DebugDred,
    # Optional descriptor-capacity diagnostic; not enabled for normal runs.
    [switch]$UncappedViews
)
$ErrorActionPreference = 'Stop'
$launcher = Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'
$vodkaExe = Join-Path $RuntimeRoot 'vodka.exe'
if (-not (Test-Path -LiteralPath $launcher)) { throw "Vodka Legacy launcher not found: $launcher. Build and run Patrick once first." }
if (-not (Test-Path -LiteralPath $vodkaExe)) { throw "Vodka runtime executable not found: $vodkaExe. Rebuild Patrick with the pinned runtime." }
if ($StreamPressureMarginPct -gt 0) {
    $test6Marker = Join-Path $RuntimeRoot '.patrick-test6-stream-pressure-margin'
    if (-not (Test-Path -LiteralPath $test6Marker) -or (Get-Content -LiteralPath $test6Marker -Raw).Trim() -ne 'supported') {
        throw "A nonzero stream-pressure margin requires the separately built Test 6 runtime. Build it with Build-Patrick-Test6Runtime.ps1 first."
    }
}

# Supported by the pinned Vodka Legacy v0.8.8 source. These are session-scoped.
$profileEnv = [ordered]@{
    LARP_ALIAS_SHARE = '1'
    LARP_PACK_COPIES = '1'
    LARP_STREAM_PRESSURE = '1'
    LARP_STREAM_PRESSURE_MARGIN_PCT = [string]$StreamPressureMarginPct
    LARP_HOST_RAM_FLOOR_MB = '768'
    LARP_NOTE_BUFFERS = '1'
    LARP_CARD_TIMES = '1'
    LARP_SESSION_WATCH = '1'
}
if ($UncappedViews) { $profileEnv['LARP_UNCAPPED_VIEWS'] = '1' }
$oldEnv = @{}
foreach ($name in $profileEnv.Keys) {
    $oldEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    [Environment]::SetEnvironmentVariable($name, $profileEnv[$name], 'Process')
}
$launchArgs = @{ Console = $Console; ShadowMode = '0' }
if ($GameExe) { $launchArgs.GameExe = $GameExe }
if ($StreamBudget -gt 0) { $launchArgs.StreamBudget = $StreamBudget }
if ($CardBudget -gt 0) { $launchArgs.CardBudget = $CardBudget }
if ($DebugDred) { $launchArgs.DebugDred = $true }

$logDir = Join-Path $RuntimeRoot 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$profileLog = Join-Path $logDir "patrick-rdna1-profile-$stamp.txt"
$gpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notmatch 'Basic Display|Microsoft' } | Select-Object -First 1
$runtimeMarker = (Get-Content (Join-Path $RuntimeRoot '.patrick-upstream-version') -Raw -ErrorAction SilentlyContinue)
@(
    'Patrick RDNA1 experimental memory profile'
    "StartedLocal=$((Get-Date).ToString('o'))"
    "RuntimeMarker=$($runtimeMarker.Trim())"
    "VodkaExeVersion=$((Get-Item $vodkaExe).VersionInfo.FileVersion)"
    "VodkaExeSHA256=$((Get-FileHash -LiteralPath $vodkaExe -Algorithm SHA256).Hash)"
    "VodkaExeBytes=$((Get-Item $vodkaExe).Length)"
    "UncappedViewsDiagnostic=$([bool]$UncappedViews)"
    "Console=$Console"
    "GPU=$($gpu.Name)"
    "DriverVersion=$($gpu.DriverVersion)"
    "OS=$([Environment]::OSVersion.VersionString)"
    "Processor=$((Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Name))"
    "StreamBudgetMiB=$(if ($StreamBudget -gt 0) { $StreamBudget } else { 'automatic' })"
    "CardBudgetMiB=$(if ($CardBudget -gt 0) { $CardBudget } else { 'automatic' })"
    'ShadowMode=0'
    "StreamPressureMarginPct=$StreamPressureMarginPct"
    'Environment:'
) + @($profileEnv.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) | Set-Content -LiteralPath $profileLog -Encoding UTF8

Write-Host 'Patrick RDNA1 experimental memory profile' -ForegroundColor Cyan
Write-Host "Stream budget: $(if ($StreamBudget) { "$StreamBudget MiB (explicit test)" } else { 'upstream automatic (recommended baseline)' })"
Write-Host 'Alias pool sharing: forced on'
Write-Host 'Packed small copies: forced on'
Write-Host 'Adaptive streaming pressure: enabled for the RX 5500 XT'
Write-Host "Early streaming-pressure margin: $StreamPressureMarginPct%"
Write-Host 'Host RAM floor: 768 MiB'
Write-Host 'Large allocation and copy-queue diagnostics: enabled'
Write-Host "Profile manifest: $profileLog" -ForegroundColor Yellow
Write-Host "Console target: $Console"
Write-Host "Card budget: $(if ($CardBudget -gt 0) { "$CardBudget MiB (explicit pressure test)" } else { 'automatic' })"
Write-Host 'Shadows: full (ShadowMode=0)'
Write-Host 'Texture detail follows upstream adaptive pressure; this profile no longer forces an extra-low stream target.'
if ($UncappedViews) { Write-Host 'WARNING: uncapped descriptor heap probe enabled; diagnostic only, may fail or destabilize some drivers.' -ForegroundColor Yellow }

$exitCode = 0
try {
    & $launcher @launchArgs
    if ($null -ne $LASTEXITCODE) { $exitCode = $LASTEXITCODE }
}
finally {
    foreach ($name in $profileEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $oldEnv[$name], 'Process')
    }
    Add-Content -LiteralPath $profileLog -Value @(
        "FinishedLocal=$((Get-Date).ToString('o'))"
        "ExitCode=$exitCode"
    ) -Encoding UTF8
}
exit $exitCode
