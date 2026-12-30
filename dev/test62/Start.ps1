[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')][string]$Trial='PatrickUnified',
    [string]$GameExe=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving',
    [switch]$Clean,
    [switch]$Native,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 62 has no verified Windows candidate in this checkout.' }
if ($Clean -and ($Preload -or $PreloadAll)) { throw 'Choose preparation or a drive.' }
[void]$PSBoundParameters.Remove('Clean')
[void]$PSBoundParameters.Remove('Native')
$PSBoundParameters['Trial']=$Trial
$PSBoundParameters['Test62']=$true
$PSBoundParameters['ProfileGpu']=!$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration']=62 }

$old=@{}
foreach ($key in 'PATRICK_REFRESH22','PATRICK_TOPOLOGY17','PATRICK_ASSET16_DISABLE','LARP_D3D12_DRED','PATRICK_NAVI62') {
    $old[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    $env:PATRICK_NAVI62=if ($Native) { '0' } else { '1' }
    $env:PATRICK_REFRESH22=$null
    $env:PATRICK_TOPOLOGY17='0'
    $env:PATRICK_ASSET16_DISABLE='0'
    $env:LARP_D3D12_DRED=$null
    & "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
}
