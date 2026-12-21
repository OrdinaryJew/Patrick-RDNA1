# Return only the validated path on the success stream.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Candidate','PresentMon')][string]$Package,
    [string]$PackageDirectory,
    [string]$LocalFile
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Package -eq 'Candidate') {
    $recordPath = Join-Path $PSScriptRoot 'test16-artifact.json'
    if (!(Test-Path -LiteralPath $recordPath -PathType Leaf)) { throw 'Test 16 candidate is not yet pinned. Wait for the verified Windows build and pull the updated branch.' }
    $record = Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json
    if ($record.sha256 -notmatch '^[0-9a-f]{64}$' -or $record.artifact -notmatch '^\d+$' -or $record.commit -notmatch '^[0-9a-f]{40}$') {
        throw 'Invalid Test 16 package metadata.'
    }
    $prefix = $record.commit.Substring(0,8)
    $name = "Patrick-Test16-Candidate-$prefix.zip"
    $sha = $record.sha256
    $urls = @(
        "https://github.com/OrdinaryJew/Patrick-RDNA1/releases/download/patrick-test16-$prefix/$name"
        "https://nightly.link/OrdinaryJew/Patrick-RDNA1/actions/artifacts/$($record.artifact).zip"
    )
    $pattern = "Patrick-Test16-Candidate-$prefix*.zip"
} else {
    $name = 'PresentMon-2.6.0-x64.exe'
    $sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
    $urls = @("https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name")
    $pattern = $name
}
function Test-PatrickPackage([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $sha)
}
if ($LocalFile) {
    if (-not (Test-PatrickPackage $LocalFile)) { throw "Invalid $Package file or SHA-256 mismatch: $LocalFile" }
    return (Get-Item -LiteralPath $LocalFile).FullName
}
$cache = if ($PackageDirectory) { $PackageDirectory } else { Join-Path $env:LOCALAPPDATA 'Patrick\Test16\packages' }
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
        $downloaded = $false
        foreach ($url in $urls) {
            if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
            Write-Host "Fetching $name from $url"
            & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $temp $url
            if ($LASTEXITCODE -eq 0 -and (Test-PatrickPackage $temp)) {
                $downloaded = $true
                break
            }
            Write-Warning "Download unavailable or SHA-256 mismatch; trying another source if available."
        }
        # gh may already be authenticated on the machine (or via a CI token).
        # Copy the raw response as bytes: Windows PowerShell 5.1 text redirection corrupts ZIPs.
        if (!$downloaded -and $Package -eq 'Candidate') {
            $gh = Get-Command gh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($gh) {
                if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
                Write-Host 'Trying the authenticated GitHub Actions artifact download.'
                $info = New-Object System.Diagnostics.ProcessStartInfo
                $info.FileName = $gh.Source
                $info.Arguments = "api repos/OrdinaryJew/Patrick-RDNA1/actions/artifacts/$($record.artifact)/zip"
                $info.UseShellExecute = $false
                $info.RedirectStandardOutput = $true
                $process = [System.Diagnostics.Process]::Start($info)
                try {
                    $stream = [System.IO.File]::Create($temp)
                    try { $process.StandardOutput.BaseStream.CopyTo($stream) }
                    finally { $stream.Dispose() }
                    $process.WaitForExit()
                    $downloaded = $process.ExitCode -eq 0 -and (Test-PatrickPackage $temp)
                } finally {
                    $process.Dispose()
                }
            }
        }
        if (!$downloaded) {
            if ($Package -eq 'Candidate') {
                throw "Could not fetch a verified $name. Sign into GitHub and download https://github.com/OrdinaryJew/Patrick-RDNA1/actions/artifacts/$($record.artifact) into Downloads, or pass its path with Warmup -Zip. Existing runtimes were left intact."
            }
            throw "Could not fetch a verified $name. Existing runtimes were left intact."
        }
    }
    if (-not (Test-PatrickPackage $temp)) { throw "$name failed SHA-256 verification. Stopping." }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}

