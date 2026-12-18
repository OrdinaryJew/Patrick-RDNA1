[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$GameExe = '',
    [ValidateSet('series-s', 'series-x')]
    [string]$Console = 'series-s',
    [ValidateRange(0, 1048576)]
    [int]$StreamBudget = 0,
    [ValidateRange(0, 1048576)]
    [int]$CardBudget = 0,
    [switch]$DebugDred
)

$ErrorActionPreference = 'Stop'
$launcher = Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'
if (-not (Test-Path -LiteralPath $launcher)) {
    throw "Vodka Legacy launcher not found: $launcher. Build and run Patrick once first."
}

# Keep the upstream-recommended WDDM residency policy explicit and reproducible.
$env:LARP_RESIDENCY_PRIORITY = '1'
$env:LARP_RESIDENCY_ALIAS_POOL = '1'
$env:LARP_SESSION_WATCH = '1'

$launchArgs = @{
    Console = $Console
    ShadowMode = '0' # Full shadow meshes; avoid modes that omit shadow geometry.
}
if ($GameExe) { $launchArgs.GameExe = $GameExe }
if ($StreamBudget -gt 0) { $launchArgs.StreamBudget = $StreamBudget }
if ($CardBudget -gt 0) { $launchArgs.CardBudget = $CardBudget }
if ($DebugDred) { $launchArgs.DebugDred = $true }

Write-Host 'Patrick RDNA1 controlled test profile' -ForegroundColor Cyan
Write-Host 'Shadows: full (ShadowMode=0)'
Write-Host 'WDDM residency priority: enabled'
Write-Host 'Shared alias-pool priority: enabled'
Write-Host 'Session watch: enabled'
Write-Host ("Stream budget: {0}" -f $(if ($StreamBudget) { "$StreamBudget MB" } else { 'upstream automatic' }))
Write-Host ("Card budget: {0}" -f $(if ($CardBudget) { "$CardBudget MB" } else { 'upstream automatic' }))
Write-Host 'No forced system-memory allocation or unverified AMD shader override is applied.'
& $launcher @launchArgs
exit $LASTEXITCODE
