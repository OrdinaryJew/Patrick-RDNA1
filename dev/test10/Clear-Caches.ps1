[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param([switch]$Delete)
& "$PSScriptRoot\..\test1\Clear-Caches.ps1" -Generation 10 @PSBoundParameters
