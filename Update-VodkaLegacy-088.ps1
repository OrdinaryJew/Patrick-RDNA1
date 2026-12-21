# Downloads and stages the pinned Vodka Legacy v0.8.8 Windows x64 preview for Patrick testing.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$runtime = Join-Path $root 'dist\Runtimes\VodkaNoMesh'
$work = Join-Path $env:TEMP ('Patrick-VodkaLegacy-088-' + [guid]::NewGuid().ToString('N'))
$zip = Join-Path $work 'vodka-nomesh-v0.8.8-win64.zip'
$extract = Join-Path $work 'extract'
$url = 'https://github.com/cgz12345/vodka-legacy/releases/download/v0.8.8/vodka-nomesh-v0.8.8-win64.zip'
$expectedSha256 = '5bae52410780a4f5446ac9d705e174f38271b0d4c90e0e66b4303fff6812b8cd'
New-Item -ItemType Directory -Force -Path $work, $extract | Out-Null
try {
    Write-Host '[1/4] Downloading pinned Vodka Legacy v0.8.8 preview...' -ForegroundColor Yellow
    Invoke-WebRequest -Uri $url -OutFile $zip
    $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expectedSha256) {
        throw "Runtime ZIP SHA-256 mismatch. Expected $expectedSha256; got $actual. Nothing was installed."
    }
    Write-Host '[2/4] Extracting and validating package...' -ForegroundColor Yellow
    Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
    $vodka = Get-ChildItem -LiteralPath $extract -Filter 'vodka.exe' -File -Recurse | Select-Object -First 1
    if (!$vodka) { throw 'The verified archive does not contain vodka.exe.' }
    $source = $vodka.Directory.FullName
    $launch = Get-ChildItem -LiteralPath $extract -Filter 'Launch-LARP-NoMesh.ps1' -File -Recurse | Select-Object -First 1
    if (!$launch) { throw 'The verified archive does not contain Launch-LARP-NoMesh.ps1.' }
    $sdl = Get-ChildItem -LiteralPath $extract -Filter 'SDL3.dll' -File -Recurse | Select-Object -First 1
    if (!$sdl) { throw 'The verified archive does not contain SDL3.dll.' }
    Write-Host '[3/4] Installing runtime files (existing user data is not deleted)...' -ForegroundColor Yellow
    New-Item -ItemType Directory -Force -Path $runtime | Out-Null
    Get-ChildItem -LiteralPath $source -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $runtime -Recurse -Force
    }
    if ($launch.FullName -ne (Join-Path $runtime 'Launch-LARP-NoMesh.ps1')) {
        Copy-Item -LiteralPath $launch.FullName -Destination (Join-Path $runtime 'Launch-LARP-NoMesh.ps1') -Force
    }
    if ($sdl.FullName -ne (Join-Path $runtime 'SDL3.dll')) {
        Copy-Item -LiteralPath $sdl.FullName -Destination (Join-Path $runtime 'SDL3.dll') -Force
    }
    Set-Content -LiteralPath (Join-Path $runtime '.patrick-upstream-version') -Value 'vodka-legacy-v0.8.8' -NoNewline
    Write-Host '[4/4] Runtime staged successfully.' -ForegroundColor Green
    Write-Host "Runtime folder: $runtime" -ForegroundColor Cyan
    Write-Host "Verified SHA-256: $actual" -ForegroundColor Cyan
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
