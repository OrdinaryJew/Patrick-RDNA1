# Rebuild and validate Patrick Test 16 from the pinned Vodka Legacy 0.8.0 source.
# This script is build-only: it never installs a runtime, changes game settings, or launches GTA VI.
[CmdletBinding()]
param(
    [ValidateSet("All","Tests","Release")][string]$Phase = "All",
    [string]$SourceRoot = (Join-Path $env:USERPROFILE 'Documents\GitHub\Patrick-Vodka-Test16')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$LegacyCommit = '5df866d324069c4991508f8d14d1492eebae852e'
$UpstreamCommit = '7fc1ea06e380a0159d895c24743615d24f23bcdc'
$ExpectedTree = 'f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41'

function Invoke-Checked {
    param(
        [Parameter(Mandatory=$true)][string]$Program,
        [Parameter(Mandatory=$true)][string[]]$Arguments,
        [switch]$Capture
    )
    $savedPreference = $ErrorActionPreference
    try {
        # Windows PowerShell 5.1 can promote native stderr to NativeCommandError
        # when ErrorActionPreference=Stop, even when the native exit code is zero.
        $ErrorActionPreference = 'Continue'
        if ($Capture) {
            # Capture only when the caller needs to inspect output (for example,
            # a Git SHA or generated fingerprint).
            $output = @(& $Program @Arguments 2>&1)
            $exitCode = $LASTEXITCODE
            $lines = @($output | ForEach-Object { $_.ToString() })
            if ($exitCode -ne 0) {
                throw "$Program failed with exit code $exitCode. $($lines -join [Environment]::NewLine)"
            }
            return ,$lines
        }

        # Stream normal command output as it arrives. Previously every native
        # command was buffered in an array, hiding Cargo's progress for minutes
        # or hours and making long test/build stages appear frozen.
        & $Program @Arguments 2>&1 | ForEach-Object { Write-Host $_ }
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedPreference
    }

    if ($exitCode -ne 0) {
        throw "$Program failed with exit code $exitCode."
    }
}
$PythonCommand = $null
$PythonPrefix = @()
# Prefer the interpreter explicitly placed on PATH by setup-python (CI) or
# selected by the user's shell. The py launcher can silently choose a newer,
# unrelated global interpreter when multiple Python versions are installed.
if (Get-Command python -ErrorAction SilentlyContinue) {
    try {
        Invoke-Checked 'python' @('--version')
        $PythonCommand = 'python'
    } catch {
        Write-Warning 'The python command is only a non-working alias or could not start.'
    }
}
if (-not $PythonCommand -and (Get-Command py -ErrorAction SilentlyContinue)) {
    try {
        Invoke-Checked 'py' @('-3','--version')
        $PythonCommand = 'py'
        $PythonPrefix = @('-3')
    } catch {
        Write-Warning 'The py launcher was found but could not start Python 3.'
    }
}
if (-not $PythonCommand) {
    throw 'A working Python 3 installation is required. The Microsoft Store python alias is not sufficient.'
}
function Invoke-PythonChecked {
    param([string[]]$Arguments,[switch]$Capture)
    Invoke-Checked $PythonCommand ($PythonPrefix + $Arguments) -Capture:$Capture
}

# Resolve the actual interpreter executable once. Rust's integration tests spawn
# Python directly, so the launcher alias ("py") alone is not sufficient.
$PythonExecutableLines = Invoke-PythonChecked @('-c','import sys; print(sys.executable)') -Capture
$PythonExecutable = $PythonExecutableLines[-1].Trim()
if (-not (Test-Path -LiteralPath $PythonExecutable -PathType Leaf)) {
    throw "Python reported a missing executable path: $PythonExecutable"
}
Write-Host "Python executable: $PythonExecutable" -ForegroundColor DarkGray

foreach ($tool in @('git','cargo')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Required tool not found: $tool"
    }
}

$SourceRoot = [IO.Path]::GetFullPath($SourceRoot)
if (-not (Test-Path (Join-Path $SourceRoot '.git'))) {
    if (Test-Path $SourceRoot) {
        throw "SourceRoot exists but is not a Git checkout: $SourceRoot"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $SourceRoot) | Out-Null
    Invoke-Checked git @('clone','--no-tags','--branch','vodka-dev','https://github.com/cgz12345/vodka-legacy.git',$SourceRoot)
}

Write-Host "[1/7] Pinning the Legacy preparation recipe..." -ForegroundColor Cyan
Invoke-Checked git @('-C',$SourceRoot,'fetch','--no-tags','origin','vodka-dev')
Invoke-Checked git @('-C',$SourceRoot,'checkout','--detach',$LegacyCommit)
$legacyHead = (Invoke-Checked git @('-C',$SourceRoot,'rev-parse','HEAD') -Capture)[0].Trim()
if ($legacyHead -ne $LegacyCommit) {
    throw "Unexpected Legacy source commit: $legacyHead"
}
$prepare = Join-Path $SourceRoot 'tools\prepare-vodka080.py'
if (-not (Test-Path $prepare -PathType Leaf)) {
    throw "Pinned Legacy 0.8.0 preparation recipe missing: $prepare"
}

$Base = Join-Path $SourceRoot 'vodka-base'
$Candidate = Join-Path $SourceRoot 'vodka-candidate-test16'
$LedgerPath = Join-Path $SourceRoot 'candidate-test16.json'
if (-not (Test-Path (Join-Path $Base '.git'))) {
    New-Item -ItemType Directory -Force -Path $Base | Out-Null
    Invoke-Checked git @('-C',$Base,'init')
}
Invoke-Checked git @('-C',$Base,'config','core.autocrlf','false')
Invoke-Checked git @('-C',$Base,'config','core.longpaths','true')
Invoke-Checked git @('-C',$Base,'fetch','--depth=1','--no-tags','https://github.com/skuza-oss/vodka.git',"$($UpstreamCommit):refs/heads/vodka080")
$upstreamTree = (Invoke-Checked git @('-C',$Base,'rev-parse','vodka080^{tree}') -Capture)[0].Trim()
if ($upstreamTree -ne $ExpectedTree) {
    throw "Upstream 0.8.0 tree mismatch: $upstreamTree"
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (Test-Path $Candidate) {
    $archive = Join-Path $SourceRoot "vodka-candidate-test16-previous-$stamp"
    Move-Item -LiteralPath $Candidate -Destination $archive
    Write-Host "Preserved previous candidate: $archive" -ForegroundColor Yellow
}
if (Test-Path $LedgerPath) {
    $ledgerArchive = Join-Path $SourceRoot "candidate-test16-previous-$stamp.json"
    Move-Item -LiteralPath $LedgerPath -Destination $ledgerArchive
    Write-Host "Preserved previous source ledger: $ledgerArchive" -ForegroundColor Yellow
}

Write-Host "[2/7] Reconstructing the clean, manifest-pinned candidate..." -ForegroundColor Cyan
Push-Location $SourceRoot
try {
    Invoke-PythonChecked @('tools/prepare-vodka080.py','--vodka','vodka-base','--out','vodka-candidate-test16','--ledger','candidate-test16.json')
}
finally {
    Pop-Location
}
if (-not (Test-Path $LedgerPath -PathType Leaf)) {
    throw "Preparation did not create the source ledger: $LedgerPath"
}
$ledger = Get-Content -LiteralPath $LedgerPath -Raw | ConvertFrom-Json
if ($ledger.vodka_commit -ne $UpstreamCommit -or $ledger.upstream_tree -ne $ExpectedTree) {
    throw 'Source ledger does not match the pinned upstream commit/tree.'
}
$sourceFiles = @($ledger.source_files_sha256.PSObject.Properties)
if ($sourceFiles.Count -lt 100) {
    throw "Source ledger has an implausible tracked-file count: $($sourceFiles.Count)"
}
foreach ($entry in $sourceFiles) {
    $file = Join-Path $Candidate ($entry.Name -replace '/', '\')
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Candidate is missing a ledger-tracked file: $($entry.Name)"
    }
    $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne [string]$entry.Value) {
        throw "Candidate is not pristine at $($entry.Name). Expected $($entry.Value); found $actual. Refusing to patch."
    }
}
Write-Host "Verified $($sourceFiles.Count) candidate files against the preparation ledger." -ForegroundColor Green

$VisualPatch = Join-Path $PSScriptRoot 'tools\patches\test8-visual-quality.patch'
$RepairPatch = Join-Path $PSScriptRoot 'tools\patches\test8-repair.patch'
$PerformancePatch = Join-Path $PSScriptRoot 'tools\patches\test9-performance.txt'
$ReleasePatch = Join-Path $PSScriptRoot 'tools\patches\test16-release-headroom.txt'
$FitPatch = Join-Path $PSScriptRoot 'tools\patches\test15-fit.txt'
$HeadroomPatch = Join-Path $PSScriptRoot 'tools\patches\test14-headroom.txt'
$StreamPatch = Join-Path $PSScriptRoot 'tools\patches\test13-streaming.txt'
$ResidencyPatch = Join-Path $PSScriptRoot 'tools\patches\test12-residency.txt'
$VramPatch = Join-Path $PSScriptRoot 'tools\patches\test11-vram.txt'
$ScenePatch = Join-Path $PSScriptRoot 'tools\patches\test10-scene.txt'
foreach ($patch in @($VisualPatch,$RepairPatch,$PerformancePatch,$ScenePatch,$VramPatch,$ResidencyPatch,$StreamPatch,$HeadroomPatch,$FitPatch,$ReleasePatch)) {
    if (-not (Test-Path -LiteralPath $patch -PathType Leaf)) {
        throw "Required Test 16 patch is missing: $patch"
    }
}

Write-Host "[3/7] Checking and applying the visual-quality patch..." -ForegroundColor Cyan
# The preparation recipe exports a plain directory without .git. Running
# git apply inside it inherits the Legacy checkout's subdirectory filter
# and silently skips root-relative paths. Apply from the checkout root.
$destination = '--directory=' + (Split-Path -Leaf $Candidate)
foreach ($patch in @($VisualPatch, $RepairPatch, $PerformancePatch, $ScenePatch,$VramPatch,$ResidencyPatch,$StreamPatch,$HeadroomPatch,$FitPatch,$ReleasePatch)) {
    if ($patch -eq $RepairPatch) {
        Write-Host "[4/7] Checking and applying the RDNA1 reliability repair..." -ForegroundColor Cyan
    }
    Invoke-Checked git @('-C',$SourceRoot,'apply',$destination,'--check','--whitespace=error-all',$patch)
    Invoke-Checked git @('-C',$SourceRoot,'apply',$destination,'--verbose','--whitespace=error-all',$patch)
    Invoke-Checked git @('-C',$SourceRoot,'apply',$destination,'--reverse','--check',$patch)
}

# All Rust changes are checked in as unified diffs against the pinned candidate.
$vendorPath = Join-Path $Candidate 'crates\larp-gpu\src\vendor.rs'
$vendorSource = (Get-Content -LiteralPath $vendorPath -Raw).Replace("`r`n", "`n")
if (-not (Test-Path (Join-Path $Candidate 'tools\fetch-ffx.ps1') -PathType Leaf)) {
    throw 'FFX preparation script missing from the candidate.'
}
$VerifyScript = Join-Path $SourceRoot 'tools\verify-vodka071-deployment.py'
if (-not (Test-Path $VerifyScript -PathType Leaf)) {
    throw "Shader deployment verifier missing: $VerifyScript"
}

# Compile the very same scanner and assertions without any GPU or Cargo dependencies.
# This is an early diagnostic only: the full Cargo test suite still runs afterward.
Write-Host 'Running standalone vendor-policy scanner before compiling the candidate...' -ForegroundColor Cyan
$scannerStart = '    // Preserve line numbers, quoted strings and code following nested comments.'
$scannerIndex = $vendorSource.IndexOf($scannerStart)
if ($scannerIndex -lt 0 -or $scannerIndex -ne $vendorSource.LastIndexOf($scannerStart)) {
    throw 'Could not uniquely locate the standalone scanner extraction boundary.'
}
$scannerConstants = [regex]::Matches($vendorSource, '(?m)^(?:pub\(crate\) )?const (?:AMD|NVIDIA|INTEL): u32 = 0x[0-9a-fA-F]+;')
if ($scannerConstants.Count -ne 3) {
    throw 'Could not extract all three vendor constants.'
}
$scannerEnd = $vendorSource.IndexOf("`n}", $scannerIndex)
if ($scannerEnd -lt 0) { throw "Could not locate the scanner test module closing brace." }
$scannerSource = (($scannerConstants | ForEach-Object { $_.Value }) -join "`n") + "`n#[cfg(test)] mod tests { use super::*;`n" + $vendorSource.Substring($scannerIndex, $scannerEnd + 2 - $scannerIndex)
$scannerDir = Join-Path ([IO.Path]::GetTempPath()) ("patrick-vendor-lint-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $scannerDir | Out-Null
$oldManifestDir = $env:CARGO_MANIFEST_DIR
try {
    $scannerFile = Join-Path $scannerDir 'vendor_scan.rs'
    $scannerExe = Join-Path $scannerDir 'vendor_scan.exe'
    Set-Content -LiteralPath $scannerFile -Value $scannerSource -Encoding UTF8 -NoNewline
    $env:CARGO_MANIFEST_DIR = Join-Path $Candidate 'crates\larp-gpu'
    Invoke-Checked rustc @('--edition=2024','--test',$scannerFile,'-o',$scannerExe)
    Invoke-Checked $scannerExe @('--test-threads=1')
}
finally {
    $env:CARGO_MANIFEST_DIR = $oldManifestDir
    Remove-Item -LiteralPath $scannerDir -Recurse -Force
}

Write-Host "[5/7] Fetching and hash-verifying the pinned FidelityFX SDK..." -ForegroundColor Cyan
$previousFfxDir = $env:LARP_FFX_DIR
$previousBuildId = $env:VODKA_BUILD_ID
$previousPython = $env:PYTHON
$previousPath = $env:Path
try {
    # The SDK fetcher writes to target\ffx-fg-v2.4.0\stock. Remove any inherited
    # override so Cargo cannot silently consume a stale SDK directory elsewhere.
    Remove-Item Env:LARP_FFX_DIR -ErrorAction SilentlyContinue
    Push-Location $Candidate
    try {
        & .\tools\fetch-ffx.ps1
        if (-not (Test-Path (Join-Path $Candidate 'target\ffx-fg-v2.4.0\stock') -PathType Container)) {
            throw 'The verified FidelityFX SDK cache was not created.'
        }

        # The same vendor-policy unit test is part of the full suite below,
        # after the standalone scanner has already passed. Avoid compiling
        # larp-gpu twice under different workspace feature selections.

        Write-Host "[6/7] Running the complete selected Rust test suites..." -ForegroundColor Cyan
        $env:PYTHON = $PythonExecutable

        # Some Rust tests spawn `python` by executable name rather than reading
        # the PYTHON variable. Put the interpreter selected above first on PATH,
        # then verify that PowerShell resolves that exact executable.
        $pythonDirectory = Split-Path -Parent $PythonExecutable
        $env:Path = "$pythonDirectory;$env:Path"
        $resolvedPython = (Get-Command python -ErrorAction Stop).Source
        if ([IO.Path]::GetFullPath($resolvedPython) -ne [IO.Path]::GetFullPath($PythonExecutable)) {
            throw "Python PATH resolution mismatch. Expected $PythonExecutable; found $resolvedPython"
        }
        # Keep process-global resource eviction tests deterministic; the upstream suite shares global caches.
        if ($Phase -ne 'Release') {
            Invoke-Checked cargo @('test','--locked','--no-fail-fast','-p','larp','-p','larp-game','-p','larp-gpu','-p','larp-shader','-p','larp-hle','--','--test-threads=1')
        }
        if ($Phase -eq 'Tests') { return }

        $buildDate = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
        $buildId = "$($UpstreamCommit.Substring(0,12))-$buildDate"
        $env:VODKA_BUILD_ID = $buildId
        Write-Host "[7/7] Building the release executable..." -ForegroundColor Cyan
        Invoke-Checked cargo @('build','--locked','--release','-p','larp')
    }
    finally {
        Pop-Location
    }

    $BuiltExe = Join-Path $Candidate 'target\release\vodka.exe'
    $BuiltShaders = Join-Path $Candidate 'target\shader-replace'
    if (-not (Test-Path $BuiltExe -PathType Leaf)) {
        throw "Release executable missing: $BuiltExe"
    }
    if (-not (Test-Path $BuiltShaders -PathType Container)) {
        throw "Shader replacement pack missing: $BuiltShaders"
    }

    Write-Host 'Verifying source shader metadata and built shader deployment...' -ForegroundColor Cyan
    Invoke-PythonChecked @($VerifyScript,'--source',$Candidate,'--deployment',$BuiltShaders)
    $fingerprintLines = Invoke-PythonChecked @($VerifyScript,'--source',$Candidate,'--deployment',$BuiltShaders,'--fingerprint') -Capture
    $ShaderFingerprint = ($fingerprintLines -join '').Trim()
    if ([string]::IsNullOrWhiteSpace($ShaderFingerprint)) {
        throw 'Could not fingerprint the verified shader replacement pack.'
    }

    $exeHash = (Get-FileHash -LiteralPath $BuiltExe -Algorithm SHA256).Hash
    $exeBytes = (Get-Item -LiteralPath $BuiltExe).Length
    $resultPath = Join-Path $SourceRoot 'test16-build-only-result.txt'
    @(
        'Patrick Test 16 build-only validation'
        "LegacyCommit=$LegacyCommit"
        "UpstreamVodkaCommit=$UpstreamCommit"
        "UpstreamTree=$ExpectedTree"
        "CandidateSourceTree=$($ledger.source_tree)"
        "TrackedSourceFiles=$($sourceFiles.Count)"
        "VisualPatchSHA256=$((Get-FileHash $VisualPatch -Algorithm SHA256).Hash)"
        "ReleasePatchSHA256=$((Get-FileHash $ReleasePatch -Algorithm SHA256).Hash)"
        "FitPatchSHA256=$((Get-FileHash $FitPatch -Algorithm SHA256).Hash)"
        "HeadroomPatchSHA256=$((Get-FileHash $HeadroomPatch -Algorithm SHA256).Hash)"
        "StreamPatchSHA256=$((Get-FileHash $StreamPatch -Algorithm SHA256).Hash)"
        "ResidencyPatchSHA256=$((Get-FileHash $ResidencyPatch -Algorithm SHA256).Hash)"
        "VramPatchSHA256=$((Get-FileHash $VramPatch -Algorithm SHA256).Hash)"
        "ScenePatchSHA256=$((Get-FileHash $ScenePatch -Algorithm SHA256).Hash)"
        "PerformancePatchSHA256=$((Get-FileHash $PerformancePatch -Algorithm SHA256).Hash)"
        "RepairPatchSHA256=$((Get-FileHash $RepairPatch -Algorithm SHA256).Hash)"
        "ShaderPackFingerprint=$ShaderFingerprint"
        "BuildId=$buildId"
        "ExeSHA256=$exeHash"
        "ExeBytes=$exeBytes"
        "CandidateExe=$BuiltExe"
        "ShaderPack=$BuiltShaders"
        'RuntimeInstalled=false'
        'GameLaunched=false'
        'GameSettingsModified=false'
    ) | Set-Content -LiteralPath $resultPath -Encoding UTF8

    Write-Host 'TEST 15 BUILD AND SHADER VALIDATION PASSED.' -ForegroundColor Green
    Write-Host "Executable: $BuiltExe"
    Write-Host "SHA-256: $exeHash"
    Write-Host "Size: $exeBytes bytes"
    Write-Host "Shader fingerprint: $ShaderFingerprint"
    Write-Host "Result report: $resultPath"
    Write-Host 'Nothing was installed or launched. Gameplay and RX 5500 XT visual/performance validation remain untested.'
}
finally {
    if ($null -eq $previousFfxDir) {
        Remove-Item Env:LARP_FFX_DIR -ErrorAction SilentlyContinue
    } else {
        $env:LARP_FFX_DIR = $previousFfxDir
    }
    if ($null -eq $previousBuildId) {
        Remove-Item Env:VODKA_BUILD_ID -ErrorAction SilentlyContinue
    } else {
        $env:VODKA_BUILD_ID = $previousBuildId
    }
    if ($null -eq $previousPython) {
        Remove-Item Env:PYTHON -ErrorAction SilentlyContinue
    } else {
        $env:PYTHON = $previousPython
    }
    if ($null -eq $previousPath) {
        Remove-Item Env:Path -ErrorAction SilentlyContinue
    } else {
        $env:Path = $previousPath
    }
}
