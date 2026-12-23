[CmdletBinding()]
param(
    [switch]$StartupCheck,
    [ValidateSet('NativeControl','PatrickMesh','PatrickRender')]
    [string]$Trial = 'NativeControl',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$Clean,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 7 has no verified Windows candidate in this checkout.' }
[void]$PSBoundParameters.Remove('Clean')
if ($Clean -and $CoarseGpu) { throw 'Coarse timing requires GPU profiling.' }
$PSBoundParameters['ProfileGpu'] = !$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration'] = 7 }
$PSBoundParameters['Trial'] = $Trial
& "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
