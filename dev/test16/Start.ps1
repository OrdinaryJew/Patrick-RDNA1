[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')]
    [string]$Trial = 'PatrickUnified',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [string]$RgpCli,
    [ValidateRange(5,1000000)][int]$RgpFrame=4750,
    [switch]$Clean,
    [switch]$NoLayouts,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 16 has no verified Windows candidate in this checkout.' }
[void]$PSBoundParameters.Remove('Clean')
if ($Clean -and $CoarseGpu) { throw 'Coarse timing requires GPU profiling.' }
$PSBoundParameters['ProfileGpu'] = !$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration'] = 16 }
if ($RgpCli -and ($Clean -or $Preload -or $PreloadAll)) { throw 'RGP requires a diagnostic drive' }
if ($RgpCli) { $PSBoundParameters['RgpFrame']=$RgpFrame }
$PSBoundParameters['Test16']=$true
$PSBoundParameters['Trial'] = $Trial
[void]$PSBoundParameters.Remove('NoLayouts')
if ($NoLayouts -and ($Preload -or $PreloadAll)) { throw 'Use -NoLayouts only for comparison drives.' }
$previous=[Environment]::GetEnvironmentVariable('PATRICK_ASSET16_DISABLE','Process')
try {
    $env:PATRICK_ASSET16_DISABLE=[string][int]$NoLayouts.IsPresent
    & "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
} finally {
    [Environment]::SetEnvironmentVariable('PATRICK_ASSET16_DISABLE',$previous,'Process')
}
