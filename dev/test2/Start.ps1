[CmdletBinding()]
param(
    [ValidateSet('Control','Reference','Throughput','Room','Atlas','Trace','FullHD')]
    [string]$Trial = 'Control',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$ProfileGpu,
    [switch]$Preload,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
$PSBoundParameters['Trial'] = $Trial
& "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
