[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')]
    [string]$Trial = 'PatrickUnified',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [string]$RgpCli,
    [ValidateRange(5,1000000)][int]$RgpFrame=5500,
    [switch]$Clean,
    [switch]$NoLayouts,
    [switch]$NoTopology,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 18 has no verified Windows candidate in this checkout.' }
[void]$PSBoundParameters.Remove('Clean')
if ($Clean -and $CoarseGpu) { throw 'Coarse timing requires GPU profiling.' }
$PSBoundParameters['ProfileGpu'] = !$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration'] = 18 }
if ($RgpCli -and ($Clean -or $Preload -or $PreloadAll)) { throw 'RGP requires a diagnostic drive' }
if ($RgpCli) {
    $PSBoundParameters['RgpFrame']=$RgpFrame
    Write-Host "AMD Profile targets frame $RgpFrame. Keep driving past that frame even if PresentMon finishes first."
}
$PSBoundParameters['Test18']=$true
$PSBoundParameters['Trial'] = $Trial
[void]$PSBoundParameters.Remove('NoLayouts')
[void]$PSBoundParameters.Remove('NoTopology')
if ($NoTopology -and (!$Clean -or $Preload -or $PreloadAll -or $NoLayouts)) { throw 'Use -NoTopology for a Clean drive with layouts enabled.' }
$oldTopology=[Environment]::GetEnvironmentVariable('PATRICK_TOPOLOGY17','Process')
if ($NoLayouts -and ($Preload -or $PreloadAll)) { throw 'Use -NoLayouts only for comparison drives.' }
$previous=[Environment]::GetEnvironmentVariable('PATRICK_ASSET16_DISABLE','Process')
try {
    $env:PATRICK_TOPOLOGY17=[string][int](!$NoTopology -and !$NoLayouts)
    $env:PATRICK_ASSET16_DISABLE=[string][int]$NoLayouts.IsPresent
    & "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
} finally {
    [Environment]::SetEnvironmentVariable('PATRICK_TOPOLOGY17',$oldTopology,'Process')
    [Environment]::SetEnvironmentVariable('PATRICK_ASSET16_DISABLE',$previous,'Process')
}
