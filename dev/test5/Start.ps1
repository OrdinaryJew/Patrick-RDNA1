[CmdletBinding()]
param(
    [ValidateSet('Foundation','Compute','Combined')]
    [string]$Trial = 'Foundation',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$Clean,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
[void]$PSBoundParameters.Remove('Clean')
if ($Clean -and $CoarseGpu) { throw 'Coarse timing requires GPU profiling.' }
$PSBoundParameters['ProfileGpu'] = !$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration'] = 5 }
$PSBoundParameters['Trial'] = $Trial
& "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
