$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$target = Join-Path $env:USERPROFILE 'Documents\GitHub\Patrick-RDNA1'

if (!(Test-Path (Join-Path $target '.git'))) { throw "Patrick repository not found: $target" }
$branch = git -C $target branch --show-current
if ($branch -ne 'feature/single-exe-bootstrapper') {
    throw "Switch to feature/single-exe-bootstrapper first. Current branch: $branch"
}

Copy-Item (Join-Path $root 'bootstrapper') $target -Recurse -Force
Copy-Item (Join-Path $root 'Build-Bootstrapper.ps1') $target -Force
Copy-Item (Join-Path $root 'Package-VodkaNoMesh-Release.ps1') $target -Force
Copy-Item (Join-Path $root 'README-BOOTSTRAPPER.md') $target -Force
New-Item -ItemType Directory -Force -Path (Join-Path $target '.github\workflows') | Out-Null
Copy-Item (Join-Path $root '.github\workflows\bootstrapper-build.yml') (Join-Path $target '.github\workflows') -Force
Write-Host 'Bootstrapper source copied into the feature branch.' -ForegroundColor Green
Write-Host 'Review changes with: git status --short' -ForegroundColor Cyan
