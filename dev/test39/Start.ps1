[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')][string]$Trial='PatrickUnified',
    [string]$GameExe=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving',
    [switch]$Clean,
    [Alias('Control')][switch]$NoLocalReuse,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 39 has no verified Windows candidate in this checkout.' }
if ($NoLocalReuse -and (!$Clean -or $Preload -or $PreloadAll)) { throw 'Control mode requires a Clean drive.' }
if ($Clean -and ($Preload -or $PreloadAll)) { throw 'Choose preparation or a drive.' }
[void]$PSBoundParameters.Remove('Clean')
$PSBoundParameters['Trial']=$Trial
$PSBoundParameters['Test39']=$true
$PSBoundParameters['ProfileGpu']=!$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration']=39 }

# Both modes update every frame and reuse the existing geometry directory.
# NoLocalReuse is the shared control switch. Both arms keep local geometry. The control selects baseline compute only.
$old=@{}
foreach ($key in 'PATRICK_REFRESH22','PATRICK_TOPOLOGY17','PATRICK_ASSET16_DISABLE','LARP_D3D12_DRED') {
    $old[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    $env:PATRICK_REFRESH22=$null
    $env:PATRICK_TOPOLOGY17='0'
    $env:PATRICK_ASSET16_DISABLE='0'
    $env:LARP_D3D12_DRED=$null
    & "$PSScriptRoot\..\test1\Start.ps1" @PSBoundParameters
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
}
