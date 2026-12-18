$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$project = Join-Path $root 'bootstrapper\PatrickBootstrapper.csproj'
$runtime = Join-Path $root 'dist\Runtimes\VodkaNoMesh'
$dist = Join-Path $root 'dist'
$runtimeZip = Join-Path $dist 'PatrickRuntime.zip'
$manifestPath = Join-Path $dist 'RuntimeManifest.json'
$versionPath = Join-Path $dist 'RuntimeVersion.txt'
$output = Join-Path $dist 'bootstrapper'

foreach ($required in @('vodka.exe', 'Launch-LARP-NoMesh.ps1')) {
    if (!(Test-Path (Join-Path $runtime $required))) {
        throw "Required dependency is missing: $runtime\$required"
    }
}

New-Item -ItemType Directory -Force -Path $dist, $output | Out-Null
$stage = Join-Path $env:TEMP ('Patrick-Embedded-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
try {
    # Exclude user-generated caches/data/logs and local settings from the public package.
    robocopy $runtime $stage /E /XD cache data logs /XF vodka-nomesh-config.json .patrick-runtime-version .patrick-embedded-runtime | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Runtime staging failed (robocopy $LASTEXITCODE)." }

    Remove-Item $runtimeZip -Force -ErrorAction SilentlyContinue
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $runtimeZip -CompressionLevel Optimal

    $manifest = Get-ChildItem $stage -File -Recurse -Force | ForEach-Object {
        [PSCustomObject]@{
            Path = $_.FullName.Substring($stage.TrimEnd('\').Length + 1).Replace('\', '/')
            Length = [long]$_.Length
        }
    } | Sort-Object Path
    $manifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

    # This expensive hash is calculated only at build time, never during ordinary startup.
    $version = (Get-FileHash -LiteralPath $runtimeZip -Algorithm SHA256).Hash
    Set-Content -LiteralPath $versionPath -Value $version -NoNewline -Encoding ASCII
}
finally {
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "Embedded archive: $runtimeZip ($([math]::Round((Get-Item $runtimeZip).Length / 1MB, 1)) MB)"
Write-Host "Manifest entries: $($manifest.Count)"
dotnet publish $project -c Release -r win-x64 --self-contained true `
    -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
    -p:EnableCompressionInSingleFile=true -o $output
if ($LASTEXITCODE -ne 0) { throw 'Patrick publish failed.' }

$exe = Join-Path $output 'Patrick.exe'
if (!(Test-Path $exe)) { throw "Expected output was not created: $exe" }
$desktopExe = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick.exe'
Copy-Item $exe $desktopExe -Force
Write-Host "Built single-download executable: $exe" -ForegroundColor Green
Write-Host "Copied to Desktop: $desktopExe" -ForegroundColor Green
Write-Host "EXE size: $([math]::Round((Get-Item $exe).Length / 1MB, 1)) MB"
