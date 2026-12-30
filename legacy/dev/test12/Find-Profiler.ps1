[CmdletBinding()]
param([string[]]$Roots=@(
    "$env:USERPROFILE\Documents\AMD-Developer-Tools",
    (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'AMD-Developer-Tools'),
    "$env:ProgramFiles\AMD\Radeon Developer Tool Suite"
))
$ErrorActionPreference='Stop'
$name='RadeonDeveloperPanelCLI.exe'
foreach ($root in ($Roots | Select-Object -Unique)) {
    if (!(Test-Path -LiteralPath $root -PathType Container)) { continue }
    $found=Get-ChildItem -LiteralPath $root -Filter $name -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq $name -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
        Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if ($found) { return $found.FullName }
}
$found=Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($found) { return $found.Source }
throw "Could not find $name. Extract AMD Radeon Developer Tool Suite under Documents\AMD-Developer-Tools."
