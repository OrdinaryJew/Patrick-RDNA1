[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$OutputDirectory = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Diagnostics')
)
$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$work = Join-Path $env:TEMP "Patrick-Diagnostics-$stamp"
$archive = Join-Path $OutputDirectory "Patrick-Diagnostics-$stamp.zip"
New-Item -ItemType Directory -Force -Path $work, $OutputDirectory | Out-Null
function Add-IfPresent {
    param([string]$Source, [string]$Destination)
    if (Test-Path -LiteralPath $Source) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
        Copy-Item -LiteralPath $Source -Destination $Destination -Recurse -Force
    }
}
try {
    $system = Join-Path $work 'system'
    New-Item -ItemType Directory -Force -Path $system | Out-Null
    @('Patrick RDNA1 diagnostic capture', "Captured: $(Get-Date -Format o)", "Runtime root: $RuntimeRoot", '', '--- Windows ---') |
        Set-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    Get-CimInstance Win32_OperatingSystem |
        Select-Object Caption, Version, BuildNumber, OSArchitecture, TotalVisibleMemorySize, FreePhysicalMemory |
        Format-List | Out-String |
        Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    '--- GPU ---' | Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    Get-CimInstance Win32_VideoController |
        Select-Object Name, DriverVersion, DriverDate, AdapterRAM, VideoModeDescription |
        Format-List | Out-String |
        Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    '--- Runtime marker ---' | Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    $marker = Join-Path $RuntimeRoot '.patrick-upstream-version'
    if (Test-Path -LiteralPath $marker) {
        Get-Content -LiteralPath $marker | Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    } else {
        'Runtime marker not found.' | Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    }
    $dxdiag = Join-Path $system 'dxdiag.txt'
    $dxdiagExe = Join-Path $env:WINDIR 'System32\dxdiag.exe'
    if (Test-Path $dxdiagExe) {
        Start-Process -FilePath $dxdiagExe -ArgumentList @('/whql:off', '/t', $dxdiag) -Wait -WindowStyle Hidden
    }
    if (Test-Path -LiteralPath $RuntimeRoot) {
        Add-IfPresent (Join-Path $RuntimeRoot 'logs') (Join-Path $work 'runtime\logs')
        Add-IfPresent (Join-Path $RuntimeRoot 'vodka-nomesh-config.json') (Join-Path $work 'runtime\vodka-nomesh-config.json')
        Add-IfPresent (Join-Path $RuntimeRoot 'settings.ini') (Join-Path $work 'runtime\settings.ini')
        Add-IfPresent (Join-Path $RuntimeRoot 'config') (Join-Path $work 'runtime\config')
        Get-ChildItem -LiteralPath $RuntimeRoot -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -in @('.ini', '.toml', '.json', '.log') -and $_.Name -notmatch 'password|token|secret' } |
            ForEach-Object { Add-IfPresent $_.FullName (Join-Path $work ('runtime\root\' + $_.Name)) }
    } else {
        "Runtime directory not found: $RuntimeRoot" |
            Add-Content -LiteralPath (Join-Path $system 'report.txt') -Encoding UTF8
    }
    @'
Before sharing this archive, review it for personal paths or other private information.
It contains runtime logs/configuration and Windows/GPU diagnostics only.
It does not include the game directory, game assets, saves, shader cache, or executable binaries.
'@ | Set-Content -LiteralPath (Join-Path $work 'PLEASE-REVIEW-BEFORE-SHARING.txt') -Encoding UTF8
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive -Force }
    Compress-Archive -Path (Join-Path $work '*') -DestinationPath $archive -CompressionLevel Optimal
    Write-Host 'Diagnostic archive created:' -ForegroundColor Green
    Write-Host $archive -ForegroundColor Cyan
    Write-Host 'Review the archive before sending it. It may contain Windows usernames and local paths.' -ForegroundColor Yellow
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
