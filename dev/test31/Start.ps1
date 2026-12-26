[CmdletBinding()]
param(
    [ValidateSet('PatrickUnified')][string]$Trial='PatrickUnified',
    [string]$GameExe=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving',
    [switch]$Clean,
    [Alias('NoDirectVertex')][switch]$NoLocalReuse,
    [switch]$Preload,
    [switch]$PreloadAll,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) { throw 'Test 31 has no verified Windows candidate in this checkout.' }
if ($NoLocalReuse -and (!$Clean -or $Preload -or $PreloadAll)) { throw 'Direct vertices off requires a Clean drive.' }
if ($Clean -and ($Preload -or $PreloadAll)) { throw 'Choose preparation or a drive.' }
[void]$PSBoundParameters.Remove('Clean')
$PSBoundParameters['Trial']=$Trial
$PSBoundParameters['Test31']=$true
$PSBoundParameters['ProfileGpu']=!$Clean
if ($PreloadAll) { $PSBoundParameters['AllGeneration']=31 }

# Both Clean modes use identical layouts, render settings and instrumentation.
# The shared launcher changes only the static geometry flag for local off.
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
