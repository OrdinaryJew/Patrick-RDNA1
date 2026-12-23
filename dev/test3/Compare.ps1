[CmdletBinding()]
param([string]$Folder = [Environment]::GetFolderPath('Desktop'),
      [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
& "$PSScriptRoot\..\test2\Compare.ps1" -Generation 3 @PSBoundParameters
