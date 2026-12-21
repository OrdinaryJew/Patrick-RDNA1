# Stage a verified Actions build next to the installed runtime. Never change the baseline.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Zip,
    [string]$Baseline = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$GameExe = (Join-Path $env:USERPROFILE 'Desktop\GTA VI Game Files\game_scarlett_master.exe'),
    [switch]$Launch
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
foreach ($file in @('Launch-LARP-NoMesh.ps1','SDL3.dll','data')) {
    if (-not (Test-Path -LiteralPath (Join-Path $Baseline $file))) { throw "Baseline missing $file in $Baseline" }
}
$root = Join-Path $env:LOCALAPPDATA ('Patrick\Test16\' + [guid]::NewGuid().ToString('N'))
$package = Join-Path $root 'package'
$stage = Join-Path $root 'runtime'
New-Item -ItemType Directory -Path $stage -Force | Out-Null
Expand-Archive -LiteralPath $Zip -DestinationPath $package
$report = Join-Path $package 'test16-build-only-result.txt'
$target = Join-Path $package 'vodka-candidate-test16\target'
$meta = @{}
foreach ($line in (Get-Content -LiteralPath $report)) {
    if ($line -match '^(\w+)=(.*)$') { $meta[$Matches[1]] = $Matches[2] }
}
if ($meta.BuildId -notmatch '^7fc1ea06e380-\d{14}$' -or $meta.ExeSHA256 -notmatch '^[0-9a-fA-F]{64}$') {
    throw 'Unexpected Test 16 build report.'
}
foreach ($kind in @('visual-quality', 'repair')) {
    $key = if ($kind -eq 'repair') { 'RepairPatchSHA256' } else { 'VisualPatchSHA256' }
    $patch = Join-Path $PSScriptRoot "tools\patches\test8-$kind.patch"
    if ((Get-FileHash -LiteralPath $patch).Hash -ne $meta[$key]) { throw "Wrong branch or package for $kind" }
}
$perf = Join-Path $PSScriptRoot 'tools\patches\test9-performance.txt'
if ((Get-FileHash -LiteralPath $perf).Hash -ne $meta.PerformancePatchSHA256) { throw 'Wrong Test 9 performance patch.' }
$scene = Join-Path $PSScriptRoot 'tools\patches\test10-scene.txt'
if ((Get-FileHash -LiteralPath $scene).Hash -ne $meta.ScenePatchSHA256) { throw 'Wrong Test 10 scene patch.' }
$vram = Join-Path $PSScriptRoot 'tools\patches\test11-vram.txt'
if ((Get-FileHash -LiteralPath $vram).Hash -ne $meta.VramPatchSHA256) { throw 'Wrong Test 11 memory patch.' }
$residency = Join-Path $PSScriptRoot 'tools\patches\test12-residency.txt'
if ((Get-FileHash -LiteralPath $residency).Hash -ne $meta.ResidencyPatchSHA256) { throw 'Wrong Test 12 residency patch.' }
$stream = Join-Path $PSScriptRoot 'tools\patches\test13-streaming.txt'
if ((Get-FileHash -LiteralPath $stream).Hash -ne $meta.StreamPatchSHA256) { throw 'Wrong Test 13 streaming patch.' }
$patch = Join-Path $PSScriptRoot 'tools\patches\test14-headroom.txt'
if ((Get-FileHash -LiteralPath $patch).Hash -ne $meta.HeadroomPatchSHA256) { throw 'Wrong Test 14 headroom patch.' }
$patch = Join-Path $PSScriptRoot 'tools\patches\test15-fit.txt'
if ((Get-FileHash $patch).Hash -ne $meta.FitPatchSHA256) { throw 'Wrong Test 16 patch.' }
$patch = Join-Path $PSScriptRoot 'tools\patches\test16-release-headroom.txt'
if ((Get-FileHash -LiteralPath $patch).Hash -ne $meta.ReleasePatchSHA256) { throw 'Wrong Test 16 release patch.' }
$exe = Join-Path $stage 'vodka.exe'
Copy-Item -LiteralPath (Join-Path $target 'release\vodka.exe') -Destination $exe
if ((Get-FileHash -LiteralPath $exe).Hash -ne $meta.ExeSHA256) { throw 'Executable hash mismatch.' }
$shaders = Join-Path $target 'shader-replace'
if (-not (Get-ChildItem -LiteralPath $shaders -Recurse -File | Select-Object -First 1)) { throw 'Empty shader pack.' }
Copy-Item -LiteralPath $shaders -Destination $stage -Recurse
Copy-Item -LiteralPath (Join-Path $package 'candidate-test16.json') -Destination (Join-Path $stage 'SOURCE-LEDGER.json')
# Copy runtime dependencies and the existing data profile. Leave old binaries, backups and caches behind.
& robocopy.exe $Baseline $stage /E /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS /XD SceneCaptures Previous-* shader-replace backups logs cache /XF vodka.exe 'test*-runtime-build.txt' '.patrick-*' 'BUILD-ID.txt' 'SOURCE-LEDGER.json' 'VERSION.txt' '*.log' 'Patrick-Test*-PresentMon.csv' 'Previous-*.csv' 'mesh-mode.txt' 'capture-clock.txt' 'active-profile.txt' 'presentmon-stderr.txt' 'test15-settings-before.ini' 'test16-settings-before.ini'
if ($LASTEXITCODE -ge 8) { throw "Runtime copy failed ($LASTEXITCODE)." }
Copy-Item -LiteralPath $report -Destination (Join-Path $stage 'test16-runtime-build.txt')
Set-Content -LiteralPath (Join-Path $stage 'BUILD-ID.txt') -Value $meta.BuildId -Encoding ASCII
Set-Content -LiteralPath (Join-Path $stage 'VERSION.txt') -Value 'patrick-test16-vodka080-rdna1' -Encoding ASCII
Set-Content -LiteralPath (Join-Path $stage '.patrick-test16-v080-candidate') -Value 'supported' -Encoding ASCII
$pointer = Join-Path $env:LOCALAPPDATA 'Patrick\Test16\current-runtime.txt'
Set-Content -LiteralPath $pointer -Value $stage -Encoding UTF8
Write-Host "Test 16 runtime ready at $stage"
$global:LASTEXITCODE = 0
if ($Launch) {
    & (Join-Path $PSScriptRoot 'Run-Patrick-Test16.ps1') -RuntimeRoot $stage -GameExe $GameExe
}
