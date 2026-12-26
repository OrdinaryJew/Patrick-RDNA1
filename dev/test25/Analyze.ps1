[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '25') { throw 'Expected a Test 25 recording.' }

# Preserve the common analysis (including the Test 18 asset evidence). Report
# runs Compare-Route after the segment and trace reports are ready.
& "$PSScriptRoot\..\test18\Analyze.ps1" -Output $Output
