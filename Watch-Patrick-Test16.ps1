[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RuntimeRoot,
      [Parameter(Mandatory=$true)][string]$Session,
      [Parameter(Mandatory=$true)][string]$PresentMon,
      [ValidateRange(30,600)][int]$Seconds=300)
$ErrorActionPreference='Stop'
if (Get-Process -Name vodka -ErrorAction SilentlyContinue) { throw 'Close other runtime instances before prearming PresentMon.' }
& (Join-Path $PSScriptRoot 'Mark-Patrick-Test16.ps1') -Session $Session -PresentMon $PresentMon -Seconds $Seconds -Prearm
