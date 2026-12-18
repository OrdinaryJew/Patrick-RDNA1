$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$runtime = Join-Path $root 'dist\Runtimes\VodkaNoMesh'
$dist = Join-Path $root 'dist'
$zip = Join-Path $dist 'VodkaNoMesh-win-x64.zip'

foreach ($required in @('vodka.exe', 'Launch-LARP-NoMesh.ps1')) {
    if (!(Test-Path (Join-Path $runtime $required))) {
        throw "Required runtime file is missing: $runtime\$required"
    }
}
New-Item -ItemType Directory -Force -Path $dist | Out-Null
Remove-Item $zip -Force -ErrorAction SilentlyContinue
# The archive contains the runtime files at its root, not inside an extra folder.
$stage = Join-Path $env:TEMP ('Patrick-Runtime-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
try {
    robocopy $runtime $stage /E /XD 'cache' 'data' 'logs' /XF 'vodka-nomesh-config.json' '.patrick-runtime-version' | Out-Null
    if ($LASTEXITCODE -ge 8) { throw 'Failed to stage the runtime files.' }
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal
} finally {
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "Runtime release package created: $zip" -ForegroundColor Green
Write-Host 'Upload this ZIP to a GitHub Release using the exact asset name VodkaNoMesh-win-x64.zip.'

