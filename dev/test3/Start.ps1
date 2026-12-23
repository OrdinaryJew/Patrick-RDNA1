[CmdletBinding()]
param(
    [ValidateSet('Anchor','Batch','Steady','Cascade','Inspect','Surface')]
    [string]$Trial = 'Anchor',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$ProfileGpu,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
$PSBoundParameters['Trial'] = $Trial
& "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
