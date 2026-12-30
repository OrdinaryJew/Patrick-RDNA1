[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')]
    [string]$Trial = 'PatrickUnified',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [string]$RgpCli,
    [ValidateRange(5,1000000)][int]$RgpFrame=6400,
    [switch]$Clean,
    [switch]$Guided,
    [switch]$NoLocalReuse,
    [switch]$NoLayouts,
    [switch]$Topology,
    [switch]$AmdProfile,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 24 has no verified Windows candidate in this checkout.' }
[void]$PSBoundParameters.Remove('Clean')
if ($Guided -and ($Clean -or $AmdProfile -or $RgpCli -or $CoarseGpu -or $NoLayouts -or $Topology -or $Preload -or $PreloadAll)) {
    throw 'Use -Guided on a full diagnostic drive only.'
}
if ($NoLocalReuse -and (!$Clean -or $Topology -or $NoLayouts -or $Preload -or $PreloadAll)) { throw 'Use -NoLocalReuse on the normal clean drive only.' }
if ($Clean -and $CoarseGpu) { throw 'Coarse timing requires GPU profiling.' }
$PSBoundParameters['ProfileGpu'] = !$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration'] = 24 }
if ($RgpCli -and ($Clean -or $Preload -or $PreloadAll)) { throw 'RGP requires a diagnostic drive' }
if ($AmdProfile -and ($Clean -or $Preload -or $PreloadAll)) { throw 'Use AMD Profile on a diagnostic drive.' }
if ($RgpCli) {
    $PSBoundParameters['AmdProfile']=$true
    $PSBoundParameters['RgpFrame']=$RgpFrame
    Write-Host "Automatic 5-minute AMD sensor window. Separate RGP snapshot targets frame $RgpFrame."
}
$PSBoundParameters['Test24']=$true
$PSBoundParameters['Trial'] = $Trial
[void]$PSBoundParameters.Remove('NoLayouts')
[void]$PSBoundParameters.Remove('Topology')
if ($Topology -and (!$Clean -or $Preload -or $PreloadAll -or $NoLayouts)) { throw 'Use -Topology for a Clean drive with layouts enabled.' }
$beforeRefresh=[Environment]::GetEnvironmentVariable('PATRICK_REFRESH22','Process')
$beforeDred=[Environment]::GetEnvironmentVariable('LARP_D3D12_DRED','Process')
$oldTopology=[Environment]::GetEnvironmentVariable('PATRICK_TOPOLOGY17','Process')
if ($NoLayouts -and ($Preload -or $PreloadAll)) { throw 'Use -NoLayouts only for comparison drives.' }
$previous=[Environment]::GetEnvironmentVariable('PATRICK_ASSET16_DISABLE','Process')
try {
    $env:PATRICK_REFRESH22=$null
    $env:PATRICK_TOPOLOGY17=[string][int]$Topology.IsPresent
    if ($RgpCli) { $env:LARP_D3D12_DRED='hw' }
    $env:PATRICK_ASSET16_DISABLE=[string][int]$NoLayouts.IsPresent
    if (!$Clean -and !$Preload -and !$PreloadAll -and !$NoLayouts -and !$CoarseGpu) {
        Write-Host 'Patrick Assets scans while you drive. No guide or view markers required.' -ForegroundColor Cyan
        Write-Host 'Press Ctrl+Shift+1 at the checkpoint for a timed benchmark.'
    }
    & "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
} finally {
    [Environment]::SetEnvironmentVariable('PATRICK_REFRESH22',$beforeRefresh,'Process')
    [Environment]::SetEnvironmentVariable('LARP_D3D12_DRED',$beforeDred,'Process')
    [Environment]::SetEnvironmentVariable('PATRICK_TOPOLOGY17',$oldTopology,'Process')
    [Environment]::SetEnvironmentVariable('PATRICK_ASSET16_DISABLE',$previous,'Process')
}
