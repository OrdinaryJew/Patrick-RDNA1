[CmdletBinding()]
param([switch]$Clean,[string]$Folder=[Environment]::GetFolderPath('Desktop'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
$pin = Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
& "$PSScriptRoot\..\test3\Compare.ps1" -Generation 4 -ProfileGpu:(!$Clean) -Folder $Folder -Scene $Scene |
    Where-Object { $_.Build -eq $pin.commit }
