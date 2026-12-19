# Return only the validated path on the success stream.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Candidate','PresentMon')][string]$Package,
    [string]$LocalFile
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Package -eq 'Candidate') {
    $record = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'test9-artifact.json') -Raw | ConvertFrom-Json
    if ($record.sha256 -notmatch '^[0-9a-f]{64} {
    $name = 'PresentMon-2.6.0-x64.exe'
    $sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
    $url = "https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name"
    $pattern = $name
}
function Test-PatrickPackage([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $sha)
}
if ($LocalFile) {
    if (-not (Test-PatrickPackage $LocalFile)) { throw "Invalid $Package file or SHA-256 mismatch: $LocalFile" }
    return (Get-Item -LiteralPath $LocalFile).FullName
}
$cache = Join-Path $env:LOCALAPPDATA 'Patrick\Test9\packages'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$dest = Join-Path $cache $name
if (Test-PatrickPackage $dest) { return $dest }
$temp = Join-Path $cache ([guid]::NewGuid().ToString('N') + '.partial')
try {
    $existing = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -Filter $pattern -File -ErrorAction SilentlyContinue |
        Where-Object { Test-PatrickPackage $_.FullName } | Select-Object -First 1
    if ($existing) {
        Copy-Item -LiteralPath $existing.FullName -Destination $temp
    } else {
        Write-Host "Fetching $name from $url"
        & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $temp $url
        if ($LASTEXITCODE -ne 0) { throw "Could not fetch $name. Check the connection and artifact availability. Existing runtimes were left intact." }
    }
    if (-not (Test-PatrickPackage $temp)) { throw "$name failed SHA-256 verification. Stopping." }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
 -or $record.artifact -notmatch '^\d+ {
    $name = 'PresentMon-2.6.0-x64.exe'
    $sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
    $url = "https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name"
    $pattern = $name
}
function Test-PatrickPackage([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $sha)
}
if ($LocalFile) {
    if (-not (Test-PatrickPackage $LocalFile)) { throw "Invalid $Package file or SHA-256 mismatch: $LocalFile" }
    return (Get-Item -LiteralPath $LocalFile).FullName
}
$cache = Join-Path $env:LOCALAPPDATA 'Patrick\Test9\packages'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$dest = Join-Path $cache $name
if (Test-PatrickPackage $dest) { return $dest }
$temp = Join-Path $cache ([guid]::NewGuid().ToString('N') + '.partial')
try {
    $existing = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -Filter $pattern -File -ErrorAction SilentlyContinue |
        Where-Object { Test-PatrickPackage $_.FullName } | Select-Object -First 1
    if ($existing) {
        Copy-Item -LiteralPath $existing.FullName -Destination $temp
    } else {
        Write-Host "Fetching $name from $url"
        & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $temp $url
        if ($LASTEXITCODE -ne 0) { throw "Could not fetch $name. Check the connection and artifact availability. Existing runtimes were left intact." }
    }
    if (-not (Test-PatrickPackage $temp)) { throw "$name failed SHA-256 verification. Stopping." }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
 -or $record.commit -notmatch '^[0-9a-f]{40} {
    $name = 'PresentMon-2.6.0-x64.exe'
    $sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
    $url = "https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name"
    $pattern = $name
}
function Test-PatrickPackage([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $sha)
}
if ($LocalFile) {
    if (-not (Test-PatrickPackage $LocalFile)) { throw "Invalid $Package file or SHA-256 mismatch: $LocalFile" }
    return (Get-Item -LiteralPath $LocalFile).FullName
}
$cache = Join-Path $env:LOCALAPPDATA 'Patrick\Test9\packages'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$dest = Join-Path $cache $name
if (Test-PatrickPackage $dest) { return $dest }
$temp = Join-Path $cache ([guid]::NewGuid().ToString('N') + '.partial')
try {
    $existing = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -Filter $pattern -File -ErrorAction SilentlyContinue |
        Where-Object { Test-PatrickPackage $_.FullName } | Select-Object -First 1
    if ($existing) {
        Copy-Item -LiteralPath $existing.FullName -Destination $temp
    } else {
        Write-Host "Fetching $name from $url"
        & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $temp $url
        if ($LASTEXITCODE -ne 0) { throw "Could not fetch $name. Check the connection and artifact availability. Existing runtimes were left intact." }
    }
    if (-not (Test-PatrickPackage $temp)) { throw "$name failed SHA-256 verification. Stopping." }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
) {
        throw 'Invalid Test 9 package metadata.'
    }
    $prefix = $record.commit.Substring(0,8)
    $name = "Patrick-Test9-Candidate-$prefix.zip"
    $sha = $record.sha256
    $url = "https://nightly.link/OrdinaryJew/Patrick-RDNA1/actions/artifacts/$($record.artifact).zip"
    $pattern = "Patrick-Test9-Candidate-$prefix*.zip"
} else {
    $name = 'PresentMon-2.6.0-x64.exe'
    $sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
    $url = "https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name"
    $pattern = $name
}
function Test-PatrickPackage([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $sha)
}
if ($LocalFile) {
    if (-not (Test-PatrickPackage $LocalFile)) { throw "Invalid $Package file or SHA-256 mismatch: $LocalFile" }
    return (Get-Item -LiteralPath $LocalFile).FullName
}
$cache = Join-Path $env:LOCALAPPDATA 'Patrick\Test9\packages'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$dest = Join-Path $cache $name
if (Test-PatrickPackage $dest) { return $dest }
$temp = Join-Path $cache ([guid]::NewGuid().ToString('N') + '.partial')
try {
    $existing = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -Filter $pattern -File -ErrorAction SilentlyContinue |
        Where-Object { Test-PatrickPackage $_.FullName } | Select-Object -First 1
    if ($existing) {
        Copy-Item -LiteralPath $existing.FullName -Destination $temp
    } else {
        Write-Host "Fetching $name from $url"
        & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $temp $url
        if ($LASTEXITCODE -ne 0) { throw "Could not fetch $name. Check the connection and artifact availability. Existing runtimes were left intact." }
    }
    if (-not (Test-PatrickPackage $temp)) { throw "$name failed SHA-256 verification. Stopping." }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
