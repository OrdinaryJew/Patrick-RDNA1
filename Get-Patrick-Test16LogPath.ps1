# Resolve a fresh, Windows-safe export path for the release and historical tests.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$RuntimeRoot,
    [string]$ReleaseUserDataRoot,
    [string]$OutputDirectory = ([Environment]::GetFolderPath('Desktop')),
    [datetime]$Timestamp = (Get-Date)
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($ReleaseUserDataRoot) {
    $versionFile = Join-Path $RuntimeRoot 'VERSION.txt'
    $identity = (Get-Content -LiteralPath $versionFile -Raw).Trim()
    if ($identity -notmatch '^patrick-(\d+\.\d+\.\d+)(?:-[A-Za-z0-9.-]+)?$') {
        throw 'The installed Patrick runtime does not have a valid release version.'
    }
    $prefix = "Patrick v$($Matches[1]) - $($Timestamp.ToString('yyyy-MM-dd HH-mm-ss-fff', [Globalization.CultureInfo]::InvariantCulture))"
    $suffix = ' log'
} else {
    $prefix = "Patrick-Test16-Results-$($Timestamp.ToString('yyyyMMdd-HHmmss-fff', [Globalization.CultureInfo]::InvariantCulture))"
    $active = Join-Path $RuntimeRoot 'active-profile.txt'
    if (Test-Path -LiteralPath $active) {
        foreach ($line in (Get-Content -LiteralPath $active)) {
            if ($line -match '^Tuning=([A-Za-z0-9]+)$') { $prefix += '-' + $Matches[1]; break }
        }
    }
    $suffix = ''
}
$path = Join-Path $OutputDirectory ($prefix + $suffix)
$counter = 1
while ((Test-Path -LiteralPath $path) -or (Test-Path -LiteralPath "$path.zip")) {
    $counter++
    $path = Join-Path $OutputDirectory ($prefix + '-' + $counter + $suffix)
}
return $path
