[CmdletBinding()]
param([string]$Desktop = [Environment]::GetFolderPath('Desktop'))
& "$PSScriptRoot\..\test17\Recover.ps1" -Desktop $Desktop -Generation 25
