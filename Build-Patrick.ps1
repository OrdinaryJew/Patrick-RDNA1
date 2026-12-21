[CmdletBinding()]
param([switch]$Legacy)
if (-not $Legacy) {
    throw 'This is the historical Vodka Legacy 0.8.8 launcher builder, not the pre-release 1.0.1 candidate. See docs/PRE-RELEASE-1.0.1.md. Use -Legacy only to intentionally build the old launcher.'
}
$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$Updater = Join-Path $Root "Update-VodkaLegacy-088.ps1"
$LauncherProject = Join-Path $Root "launcher\PatrickLauncher.Wpf.csproj"
$RuntimeSource = Join-Path $Root "dist\Runtimes\VodkaNoMesh"
$Work = Join-Path $Root "obj\patrick-bundle"
$BundleRoot = Join-Path $Work "VodkaNoMesh"
$RuntimeZip = Join-Path $Work "VodkaNoMesh-runtime.zip"
$PublishDirectory = Join-Path ([Environment]::GetFolderPath("Desktop")) "Patrick-RDNA1"
$PatrickExe = Join-Path $PublishDirectory "Patrick.exe"
function Invoke-Native { param([string]$Command,[string[]]$Arguments) & $Command @Arguments; if ($LASTEXITCODE -ne 0) { throw "$Command failed with exit code $LASTEXITCODE." } }
if (!(Test-Path $LauncherProject)) { throw "Existing WPF launcher project not found: $LauncherProject" }
if (!(Test-Path $Updater)) { throw "Pinned runtime updater not found: $Updater" }
$versionMarker = Join-Path $RuntimeSource ".patrick-upstream-version"
if (!(Test-Path $versionMarker) -or (Get-Content $versionMarker -Raw).Trim() -ne "vodka-legacy-v0.8.8") {
    Write-Host "Preparing the pinned Vodka Legacy v0.8.8 test runtime..." -ForegroundColor Yellow
    & $Updater
}
foreach ($required in @("vodka.exe", "Launch-LARP-NoMesh.ps1", "SDL3.dll")) {
    if (!(Test-Path (Join-Path $RuntimeSource $required))) { throw "Required v0.8.8 runtime file is missing: $RuntimeSource\$required" }
}
Write-Host "[1/3] Preparing embedded runtime bundle..." -ForegroundColor Yellow
if (Test-Path $Work) { Remove-Item $Work -Recurse -Force }
New-Item -ItemType Directory -Force -Path $BundleRoot | Out-Null
$Excluded = @("cache", "data", "logs")
Get-ChildItem -LiteralPath $RuntimeSource -Recurse -File | ForEach-Object {
    $relative = $_.FullName.Substring($RuntimeSource.TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar).Length).TrimStart([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $parts = $relative -split '[\\/]'
    if (($parts | Where-Object { $Excluded -contains $_ }).Count -eq 0) {
        $target = Join-Path $BundleRoot $relative
        New-Item -ItemType Directory -Force -Path (Split-Path $target -Parent) | Out-Null
        Copy-Item -LiteralPath $_.FullName -Destination $target -Force
    }
}
Compress-Archive -Path (Join-Path $BundleRoot '*') -DestinationPath $RuntimeZip -CompressionLevel Optimal
$bundleMB = (Get-Item $RuntimeZip).Length / 1MB
Write-Host ("Runtime bundle: {0:N1} MB" -f $bundleMB) -ForegroundColor Green
Write-Host "[2/3] Publishing Patrick as one self-contained EXE..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path $PublishDirectory | Out-Null
Invoke-Native "dotnet" @("publish", $LauncherProject, "-c", "Release", "-r", "win-x64", "--self-contained", "true", "-p:PublishSingleFile=true", "-p:IncludeNativeLibrariesForSelfExtract=true", "-p:EnableCompressionInSingleFile=true", "-p:RuntimeBundlePath=$RuntimeZip", "-o", $PublishDirectory)
Write-Host "[3/3] Verifying output..." -ForegroundColor Yellow
if (!(Test-Path $PatrickExe)) { throw "Publish completed but Patrick.exe was not found: $PatrickExe" }
$info = Get-Item $PatrickExe
Write-Host "LEGACY BUILD SUCCESSFUL (NOT pre-release 1.0.1)" -ForegroundColor Green
Write-Host "Executable: $PatrickExe" -ForegroundColor Cyan
Write-Host ("Size: {0:N1} MB" -f ($info.Length / 1MB)) -ForegroundColor Cyan
