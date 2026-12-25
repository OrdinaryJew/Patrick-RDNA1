# Cache entry point for Test 19. Do not silently substitute the previous
# executable when there is no verified new candidate.
[CmdletBinding()]
param(
    [string]$GameExe=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [string]$CandidateZip,
    [switch]$BrowserFallback
)
$ErrorActionPreference='Stop'
if (!(Test-Path -LiteralPath "$PSScriptRoot\build.json" -PathType Leaf)) {
    throw 'Test 19 has no pinned candidate yet. Continue Test 18 and keep its cache.'
}
& "$PSScriptRoot\..\test1\Start.ps1" -Test19 -Preload -ProfileGpu -Trial PatrickUnified @PSBoundParameters
