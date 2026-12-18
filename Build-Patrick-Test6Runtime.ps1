# Reconstruct, test, build, and install the Patrick Test 6 runtime.
# The live runtime is not touched until source checks, unit tests, and release build succeed.
[CmdletBinding()]
param(
    [string]$PatrickRepo = '',
    [string]$SourceRoot = (Join-Path $env:USERPROFILE 'Documents\GitHub\Patrick-Vodka-Test6'),
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($PatrickRepo)) { $PatrickRepo = $PSScriptRoot }
if ([string]::IsNullOrWhiteSpace($PatrickRepo)) { $PatrickRepo = (Get-Location).Path }
$PatrickRepo = (Resolve-Path -LiteralPath $PatrickRepo).Path

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed with exit code $LASTEXITCODE" }
}
function Invoke-PythonChecked {
    param([string[]]$Arguments)
    # The Windows Python launcher is preferred; it avoids the broken Microsoft Store
    # 'python.exe' execution alias seen on some Windows 10/11 installations.
    if (Get-Command py -ErrorAction SilentlyContinue) {
        Invoke-Checked 'py' (@('-3') + $Arguments)
    } elseif (Get-Command python -ErrorAction SilentlyContinue) {
        Invoke-Checked 'python' $Arguments
    } else {
        throw 'Python 3 not found. Install Python 3 and ensure the py launcher is available.'
    }
}

foreach ($tool in @('git', 'cargo')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "Required tool not found: $tool" }
}
if (-not (Get-Command py -ErrorAction SilentlyContinue) -and -not (Get-Command python -ErrorAction SilentlyContinue)) {
    throw 'Python 3 not found. Install Python 3 and ensure the py launcher is available.'
}
if (-not (Test-Path (Join-Path $PatrickRepo 'tools\patch-vodka-test6-stream-pressure.py'))) {
    throw "Patrick Test 6 patcher not found in $PatrickRepo. Pull the latest branch first."
}
if (-not (Test-Path (Join-Path $RuntimeRoot 'vodka.exe'))) { throw "Installed Patrick runtime not found: $RuntimeRoot" }
if (-not (Test-Path (Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'))) { throw 'Patrick runtime launcher not found.' }

if (-not (Test-Path (Join-Path $SourceRoot '.git'))) {
    if (Test-Path $SourceRoot) { throw "SourceRoot exists but is not a Git checkout: $SourceRoot" }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $SourceRoot) | Out-Null
    Invoke-Checked git @('clone', '--branch', 'v0.8.8', 'https://github.com/cgz12345/vodka-legacy.git', $SourceRoot)
}
$tag = (& git -C $SourceRoot describe --tags --exact-match 2>$null)
if ($LASTEXITCODE -ne 0 -or $tag.Trim() -ne 'v0.8.8') {
    throw "Expected the exact cgz12345/vodka-legacy v0.8.8 source tag in $SourceRoot; found '$tag'."
}

$Base = Join-Path $SourceRoot 'vodka-base'
$Candidate = Join-Path $SourceRoot 'vodka-candidate-test6'
if (Test-Path $Candidate) {
    $archive = Join-Path $SourceRoot ("vodka-candidate-test6-previous-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Move-Item -LiteralPath $Candidate -Destination $archive
    Write-Host "Moved the previous candidate aside: $archive" -ForegroundColor Yellow
}
if (-not (Test-Path (Join-Path $Base '.git'))) {
    New-Item -ItemType Directory -Force -Path $Base | Out-Null
    Invoke-Checked git @('-C', $Base, 'init')
}
Invoke-Checked git @('-C', $Base, 'config', 'core.autocrlf', 'false')
Invoke-Checked git @('-C', $Base, 'config', 'core.longpaths', 'true')
Invoke-Checked git @('-C', $Base, 'fetch', '--no-tags', 'https://github.com/skuza-oss/vodka.git', '926b76cb0a931daeb6f8bf04cd99907f4ff2f1cf:refs/heads/vodka075')
Invoke-Checked git @('-C', $Base, 'fetch', '--no-tags', 'https://github.com/skuza-oss/vodka.git', '0f331e0875b1fec4acfb663a098a4d4bd7bc0fdc:refs/heads/vodka076')

Push-Location $SourceRoot
try {
    Invoke-PythonChecked @('tools/prepare-vodka075.py', '--vodka', 'vodka-base', '--out', 'vodka-candidate-test6', '--ledger', 'candidate-test6.json')
    Invoke-PythonChecked @('tools/verify-vodka071-source.py', '--source', 'vodka-candidate-test6', '--ledger', 'candidate-test6.json', '--expected-tree', 'afb2758358de1e55bb12284484bfd3d0a811c8c9')
    Invoke-PythonChecked @((Join-Path $PatrickRepo 'tools\patch-vodka-test6-stream-pressure.py'), '--source', $Candidate)

    Push-Location $Candidate
    try {
        & .\tools\fetch-ffx.ps1
        if ($LASTEXITCODE -ne 0) { throw "FidelityFX SDK preparation failed with exit code $LASTEXITCODE" }
        Invoke-Checked cargo @('test', '--locked', '-p', 'larp-gpu', '--lib', 'cardmem::tests')
        $commit = (& git -C $SourceRoot rev-parse HEAD).Trim()
        if ($LASTEXITCODE -ne 0) { throw 'Could not identify the pinned Vodka source commit.' }
        $buildDate = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
        $buildId = "$($commit.Substring(0,12))-$buildDate"
        $previousBuildId = $env:VODKA_BUILD_ID
        $env:VODKA_BUILD_ID = $buildId
        try {
            Invoke-Checked cargo @('build', '--locked', '--release', '-p', 'larp')
        } finally {
            $env:VODKA_BUILD_ID = $previousBuildId
        }
        Invoke-PythonChecked @((Join-Path $SourceRoot 'tools\verify-vodka071-deployment.py'), '--source', $Candidate, '--deployment', (Join-Path $Candidate 'target\shader-replace'), '--compiled', (Join-Path $Candidate 'target\shader-replace'))
    }
    finally { Pop-Location }
}
finally { Pop-Location }

$BuiltExe = Join-Path $Candidate 'target\release\vodka.exe'
$BuiltShaders = Join-Path $Candidate 'target\shader-replace'
if (-not (Test-Path $BuiltExe)) { throw "Build did not produce $BuiltExe" }
if (-not (Test-Path $BuiltShaders)) { throw "Build did not produce $BuiltShaders" }

# Save a complete pre-Test-6 runtime backup before touching the installed files.
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Backup = Join-Path $RuntimeRoot "backups\test6-baseline-$stamp"
New-Item -ItemType Directory -Force -Path $Backup | Out-Null
Copy-Item (Join-Path $RuntimeRoot 'vodka.exe') $Backup -Force
if (Test-Path (Join-Path $RuntimeRoot 'shader-replace')) {
    Copy-Item (Join-Path $RuntimeRoot 'shader-replace') $Backup -Recurse -Force
}
foreach ($name in @('.patrick-upstream-version', 'BUILD-ID.txt', 'VERSION.txt', 'SOURCE-LEDGER.json', '.patrick-test6-stream-pressure-margin', 'test6-runtime-build.txt')) {
    $path = Join-Path $RuntimeRoot $name
    if (Test-Path $path) { Copy-Item $path $Backup -Force }
}

try {
    Copy-Item $BuiltExe (Join-Path $RuntimeRoot 'vodka.exe') -Force
    $LiveShaders = Join-Path $RuntimeRoot 'shader-replace'
    if (Test-Path $LiveShaders) { Remove-Item $LiveShaders -Recurse -Force }
    Copy-Item $BuiltShaders $LiveShaders -Recurse -Force
    Copy-Item (Join-Path $SourceRoot 'candidate-test6.json') (Join-Path $RuntimeRoot 'SOURCE-LEDGER.json') -Force
    Set-Content -LiteralPath (Join-Path $RuntimeRoot 'BUILD-ID.txt') -Value $buildId -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $RuntimeRoot 'VERSION.txt') -Value 'patrick-test6-stream-pressure-margin' -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $RuntimeRoot '.patrick-upstream-version') -Value 'patrick-test6-stream-pressure-margin' -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $RuntimeRoot '.patrick-test6-stream-pressure-margin') -Value 'supported' -Encoding ASCII
    $manifest = @(
        'Patrick Test 6 runtime build'
        "BuiltLocal=$((Get-Date).ToString('o'))"
        "SourceTag=$tag"
        'UpstreamVodkaCommit=0f331e0875b1fec4acfb663a098a4d4bd7bc0fdc'
        'PatrickPatch=early-stream-pressure-margin'
        "BuildId=$buildId"
        "VodkaExeSHA256=$((Get-FileHash $BuiltExe -Algorithm SHA256).Hash)"
        "VodkaExeBytes=$((Get-Item $BuiltExe).Length)"
        'BaseSourceTree=afb2758358de1e55bb12284484bfd3d0a811c8c9'
        "PatchedCardmemSHA256=$((Get-FileHash (Join-Path $Candidate 'crates\larp-gpu\src\cardmem.rs') -Algorithm SHA256).Hash)"
        "BaselineBackup=$Backup"
    )
    $manifest | Set-Content -LiteralPath (Join-Path $RuntimeRoot 'test6-runtime-build.txt') -Encoding UTF8
}
catch {
    Copy-Item (Join-Path $Backup 'vodka.exe') (Join-Path $RuntimeRoot 'vodka.exe') -Force
    if (Test-Path (Join-Path $Backup 'shader-replace')) {
        if (Test-Path (Join-Path $RuntimeRoot 'shader-replace')) { Remove-Item (Join-Path $RuntimeRoot 'shader-replace') -Recurse -Force }
        Copy-Item (Join-Path $Backup 'shader-replace') (Join-Path $RuntimeRoot 'shader-replace') -Recurse -Force
    }
    foreach ($name in @('.patrick-upstream-version', 'BUILD-ID.txt', 'VERSION.txt', 'SOURCE-LEDGER.json', '.patrick-test6-stream-pressure-margin', 'test6-runtime-build.txt')) {
        $saved = Join-Path $Backup $name
        $live = Join-Path $RuntimeRoot $name
        if (Test-Path $saved) { Copy-Item $saved $live -Force }
        elseif (Test-Path $live) { Remove-Item $live -Force }
    }
    throw
}

Write-Host ''
Write-Host 'Patrick Test 6 runtime built, tested, and installed successfully.' -ForegroundColor Green
Write-Host "Backup: $Backup"
Write-Host "Runtime SHA-256: $((Get-FileHash (Join-Path $RuntimeRoot 'vodka.exe') -Algorithm SHA256).Hash)"
Write-Host 'Next command: .\Prepare-Patrick-Test6Settings.ps1'
