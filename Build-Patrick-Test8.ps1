# Rebuild and validate Patrick Test 8 from the pinned Vodka Legacy 0.8.0 source.
# This script is build-only: it never installs a runtime, changes game settings, or launches GTA VI.
[CmdletBinding()]
param(
    [string]$SourceRoot = (Join-Path $env:USERPROFILE 'Documents\GitHub\Patrick-Vodka-Test8')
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
$Candidate = Join-Path $SourceRoot 'vodka-candidate-test8'
$LedgerPath = Join-Path $SourceRoot 'candidate-test8.json'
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
    $archive = Join-Path $SourceRoot "vodka-candidate-test8-previous-$stamp"
    Move-Item -LiteralPath $Candidate -Destination $archive
    Write-Host "Preserved previous candidate: $archive" -ForegroundColor Yellow
}
if (Test-Path $LedgerPath) {
    $ledgerArchive = Join-Path $SourceRoot "candidate-test8-previous-$stamp.json"
    Move-Item -LiteralPath $LedgerPath -Destination $ledgerArchive
    Write-Host "Preserved previous source ledger: $ledgerArchive" -ForegroundColor Yellow
}

Write-Host "[2/7] Reconstructing the clean, manifest-pinned candidate..." -ForegroundColor Cyan
Push-Location $SourceRoot
try {
    Invoke-PythonChecked @('tools/prepare-vodka080.py','--vodka','vodka-base','--out','vodka-candidate-test8','--ledger','candidate-test8.json')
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
foreach ($patch in @($VisualPatch,$RepairPatch)) {
    if (-not (Test-Path -LiteralPath $patch -PathType Leaf)) {
        throw "Required Test 8 patch is missing: $patch"
    }
}

Write-Host "[3/7] Checking and applying the visual-quality patch..." -ForegroundColor Cyan
Push-Location $Candidate
try {
    Invoke-Checked git @('apply','--check','--whitespace=error-all',$VisualPatch)
    Invoke-Checked git @('apply','--whitespace=error-all',$VisualPatch)

    Write-Host "[4/7] Checking and applying the RDNA1 reliability repair..." -ForegroundColor Cyan
    Invoke-Checked git @('apply','--check','--whitespace=error-all',$RepairPatch)
    Invoke-Checked git @('apply','--whitespace=error-all',$RepairPatch)
}
finally {
    Pop-Location
}

# The Legacy overlay rewrites evidence.rs after the pinned upstream source is
# prepared. Apply this one-line interpreter handoff after both source patches,
# using a content match rather than a fragile line-number/context patch hunk.
$evidencePath = Join-Path $Candidate 'apps\larp\src\evidence.rs'
$evidenceText = Get-Content -LiteralPath $evidencePath -Raw
$pythonCommandPattern = 'Command::new\("python"\)'
$pythonCommandReplacement = 'Command::new(std::env::var_os("PYTHON").unwrap_or_else(|| "python".into()))'
$evidenceUpdated = [regex]::Replace($evidenceText, $pythonCommandPattern, $pythonCommandReplacement, 1)
if ($evidenceUpdated -eq $evidenceText) {
    throw 'Could not locate the Python subprocess invocation in the prepared evidence.rs source.'
}
Set-Content -LiteralPath $evidencePath -Value $evidenceUpdated -Encoding UTF8 -NoNewline
if (-not (Select-String -LiteralPath $evidencePath -SimpleMatch $pythonCommandReplacement -Quiet)) {
    throw 'Python subprocess interpreter handoff was not written to evidence.rs.'
}
Write-Host 'Applied Python interpreter handoff to prepared evidence.rs.' -ForegroundColor Green

$vendorPath = Join-Path $Candidate 'crates\larp-gpu\src\vendor.rs'
$vendorSource = Get-Content -LiteralPath $vendorPath -Raw
$exceptionAnchor = '        let base = Path::new(env!("CARGO_MANIFEST_DIR"));'
if ([regex]::Matches($vendorSource, [regex]::Escape($exceptionAnchor)).Count -ne 1) {
    throw 'Could not uniquely locate the vendor-policy test insertion point.'
}
$exceptionInsertion = @'
        exceptions.extend([
            ("ffx.rs", "Amd,"),
            ("ffx.rs", "Library::Amd => \"FSR\","),
            ("ffx.rs", "Library::Amd => {"),
            ("fsr.rs", "pub fn prepare() -> Result<String, String> { prepare_for(ffx::Library::Amd) }"),
            ("fsr.rs", "pub fn ready() -> bool { ready_for(ffx::Library::Amd) }"),
            ("fsr.rs", "pub fn version() -> Option<String> { version_for(ffx::Library::Amd) }"),
            ("fsrfg.rs", "let host = crate::host::host().filter(|_| library == ffx::Library::Amd && wanted.any());"),
            ("dlss.rs", "let library = if upscaler == DITTO { crate::ffx::Library::Ditto } else { crate::ffx::Library::Amd };"),
            ("dlssfg.rs", "if made.generator == Generator::Ditto { crate::ffx::Library::Ditto } else { crate::ffx::Library::Amd },"),
            ("host.rs", "larp_shader::emit::set_host_wave_range(o1.WaveLaneCountMin, effective);"),
            ("host.rs", "larp_shader::emit::set_ps_keep_waterfall_default(is_amd && !on_wine() && no_barycentrics);"),
            ("host.rs", "larp_shader::emit::sites::set_host_no_rt(no_rt);"),
            // Translator internals cannot depend on larp-gpu; these are exact
            // Legacy translator-selector publication and consumption sites.
            ("shader/emit/lower.rs", "resolve_host_float_bits(bits, host_nvidia())"),
            ("shader/emit/lower.rs", "pub fn set_host_amd(amd: bool) {"),
            ("shader/emit/lower.rs", "HOST_IS_AMD.store(amd, std::sync::atomic::Ordering::Relaxed);"),
            ("shader/emit/lower.rs", "_ => host_is_amd(),"),
            ("shader/emit/lower.rs", "pub fn set_host_nvidia(nvidia: bool) {"),
            ("shader/emit/lower.rs", "HOST_NVIDIA.store(nvidia, std::sync::atomic::Ordering::Relaxed);"),
            ("shader/emit/lower.rs", "host_is_amd(),"),
            ("shader/emit/lower.rs", "super::on_wine(),"),
            ("shader/emit/lower.rs", "on_wine: bool,"),
            ("shader/emit/lower.rs", "_ => is_amd && !on_wine,"),
            ("shader/emit/lower.rs", "set_host_wave_range(0, lanes);"),
            ("shader/emit/lower.rs", "pub fn set_host_wave_range(min: u32, max: u32) {"),
            ("shader/emit/lower.rs", "if (!host_is_amd() || buffer && !self.x.res.waterfall.loads.contains(&site))"),
            ("shader/emit/lower.rs", "&& !host_is_amd()"),
            ("shader/emit/mesh_emu.rs", "_ => super::lower::host_is_amd() && !super::on_wine(),"),
            ("shader/emit/mod.rs", "host_wave64_only, ps_keep_waterfall_enabled, set_ps_keep_waterfall_default, set_host_wave_range,"),
            ("shader/emit/mod.rs", "fn on_wine() -> bool {"),
            ("shader/emit/mod.rs", "!ntdll.is_null() && GetProcAddress(ntdll, c\"wine_get_version\".as_ptr().cast()).is_some()"),
            ("shader/emit/mod.rs", "_ => !on_wine(),"),
            ("shader/emit/mod.rs", ")) && host_is_amd() && shader_opt() & FAST_MUL_LEGACY == 0"),
            ("shader/emit/mod.rs", "fn takes(&self, host_amd: bool, hash: u64) -> bool {"),
            ("shader/emit/mod.rs", "NoLiveQuads::ByHost => host_amd && AMD_NO_LIVE_QUADS.binary_search(&hash).is_ok(),"),
            ("shader/emit/mod.rs", "fn key(&self, host_amd: bool) -> Option<String> {"),
            ("shader/emit/mod.rs", "NoLiveQuads::ByHost => host_amd.then(|| AMD_NO_LIVE_QUADS.iter().map(|h| format!(\"{h:016x}\")).collect::<Vec<_>>().join(\",\")),"),
            ("shader/emit/mod.rs", "lower::host_is_amd() && !on_wine()"),
            ("shader/emit/mod.rs", "kills_go_on_key_of(no_live_quads() != &NoLiveQuads::None, kills_go_on(), lower::host_is_amd(), kills_go_on_default())"),
            ("shader/emit/sites.rs", "pub fn set_host_no_rt(no_rt: bool) {"),
        ]);
'@
$vendorSource = $vendorSource.Replace($exceptionAnchor, "$exceptionInsertion`r`n$exceptionAnchor")
Set-Content -LiteralPath $vendorPath -Value $vendorSource -Encoding UTF8 -NoNewline
$vendorSource = Get-Content -LiteralPath $vendorPath -Raw
# hwinfo.rs is a reporting-only snapshot of adapter/OS facts, not a runtime host-policy selector.
$skipAnchor = '"vendor.rs" | "framewarp/field/tests.rs" | "host/wait_test_support.rs"'
if ([regex]::Matches($vendorSource, [regex]::Escape($skipAnchor)).Count -ne 1) {
    throw 'Could not uniquely locate the vendor-policy scanner file exclusions.'
}
$vendorSource = $vendorSource.Replace($skipAnchor, '"vendor.rs" | "framewarp/field/tests.rs" | "host/wait_test_support.rs" | "hwinfo.rs"')
Set-Content -LiteralPath $vendorPath -Value $vendorSource -Encoding UTF8 -NoNewline
$vendorSource = Get-Content -LiteralPath $vendorPath -Raw
$amdHelperAnchor = 'pub(crate) fn amd() -> bool {'
if ([regex]::Matches($vendorSource, [regex]::Escape($amdHelperAnchor)).Count -ne 1) {
    throw 'Could not uniquely locate the centralized AMD helper insertion point.'
}
$amdHelper = @'
/// Whether a reported adapter vendor ID belongs to AMD.
pub(crate) fn is_amd_id(vendor_id: u32) -> bool {
    Vendor::from(vendor_id) == Vendor::Amd
}

/// The mesh emulator's native/Wine capability gate must also work before host policy initialization.
pub(crate) fn mesh_wine() -> bool {
    crate::host::on_wine()
}

/// Preserve the translator's actual published facts, including offline fixtures.
/// Cache keys must reflect the translator state even before runtime device selection.
pub(crate) fn shader_amd() -> bool {
    emit::host_is_amd()
}
pub(crate) fn shader_rdna2() -> bool {
    emit::host_is_rdna2()
}
pub(crate) fn shader_nvidia() -> bool {
    emit::host_nvidia()
}

'@
$vendorSource = $vendorSource.Replace($amdHelperAnchor, "$amdHelper$amdHelperAnchor")
Set-Content -LiteralPath $vendorPath -Value $vendorSource -Encoding UTF8 -NoNewline

$hostPath = Join-Path $Candidate 'crates\larp-gpu\src\host.rs'
$hostSource = Get-Content -LiteralPath $hostPath -Raw
$oldHostCheck = 'let is_amd = desc.VendorId == 0x1002;'
if ([regex]::Matches($hostSource, [regex]::Escape($oldHostCheck)).Count -ne 1) {
    throw 'Could not uniquely locate the direct AMD vendor-ID check in host.rs.'
}
$hostSource = $hostSource.Replace($oldHostCheck, 'let is_amd = crate::vendor::is_amd_id(desc.VendorId);')
$oldVendorCheck = 'self.vendor_id == Some(0x1002)'
if ([regex]::Matches($hostSource, [regex]::Escape($oldVendorCheck)).Count -ne 1) {
    throw 'Could not uniquely locate the remaining direct AMD vendor-ID comparison in host.rs.'
}
$hostSource = $hostSource.Replace($oldVendorCheck, 'self.vendor_id.is_some_and(crate::vendor::is_amd_id)')
Set-Content -LiteralPath $hostPath -Value $hostSource -Encoding UTF8 -NoNewline
$meshPath = Join-Path $Candidate 'crates\larp-gpu\src\mesh_emu.rs'
$meshSource = Get-Content -LiteralPath $meshPath -Raw
foreach ($rewrite in @(
    @('larp_shader::emit::host_is_amd()', 'crate::vendor::shader_amd()'),
    @('crate::host::on_wine()', 'crate::vendor::mesh_wine()')
)) {
    if (-not $meshSource.Contains($rewrite[0])) {
        throw "Mesh policy source no longer contains expected selector: $($rewrite[0])"
    }
    $meshSource = $meshSource.Replace($rewrite[0], $rewrite[1])
}
Set-Content -LiteralPath $meshPath -Value $meshSource -Encoding UTF8 -NoNewline
# Runtime RT and shader-cache code must consume the actual translator facts
# through vendor.rs so standalone translation/cache keys keep their existing semantics.
foreach ($relativePath in @('crates\larp-gpu\src\rt.rs', 'crates\larp-gpu\src\shader_cache.rs')) {
    $policyPath = Join-Path $Candidate $relativePath
    $policySource = Get-Content -LiteralPath $policyPath -Raw
    foreach ($rewrite in @(
        @('larp_shader::emit::host_is_amd()', 'crate::vendor::shader_amd()'),
        @('larp_shader::emit::host_is_rdna2()', 'crate::vendor::shader_rdna2()'),
        @('larp_shader::emit::host_nvidia()', 'crate::vendor::shader_nvidia()')
    )) {
        $policySource = $policySource.Replace($rewrite[0], $rewrite[1])
    }
    Set-Content -LiteralPath $policyPath -Value $policySource -Encoding UTF8 -NoNewline
}
$guardPath = Join-Path $Candidate 'crates\larp-gpu\src\pipeline\make\compiler_guard.rs'
$guardSource = Get-Content -LiteralPath $guardPath -Raw
$guardOld = 'if unsafe { adapter.GetDesc1().ok()? }.VendorId != 0x1002 {'
$guardNew = 'if !crate::vendor::is_amd_id(unsafe { adapter.GetDesc1().ok()? }.VendorId) {'
if ([regex]::Matches($guardSource, [regex]::Escape($guardOld)).Count -ne 1) {
    throw 'Could not uniquely locate compiler guard vendor comparison.'
}
$guardSource = $guardSource.Replace($guardOld, $guardNew)
Set-Content -LiteralPath $guardPath -Value $guardSource -Encoding UTF8 -NoNewline
$vendorSource = Get-Content -LiteralPath $vendorPath -Raw

# Keep the original policy rules, but accumulate every violation and stale exception
# in a single test run instead of stopping at the first offending identifier.
function Replace-VendorAnchor {
    param([string]$Text, [string]$Old, [string]$New)
    if ([regex]::Matches($Text, [regex]::Escape($Old)).Count -ne 1) {
        throw "Could not uniquely locate scanner anchor: $Old"
    }
    return $Text.Replace($Old, $New)
}
# Normalize source line endings to make these checked multi-line replacements portable.
$vendorSource = $vendorSource.Replace("`r`n", "`n")
# Delete exact obsolete entries inherited from the upstream scanner, not the
# underlying checks. The standalone scanner still rejects any stale exception.
$obsoleteScannerEntries = @(
    '            (
                "shader/emit/mod.rs",
                "kills_go_on_key_of(no_live_quads(), kills_go_on(), lower::host_is_amd(), kills_go_on_default())",
            ),
',
    '            ("shader/emit/lower.rs", "pub fn set_host_amd(on: bool) {"),
',
    '            ("shader/emit/lower.rs", "amd_switch(\"LARP_HEAP_FIRST_LANE\")"),
',
    '            (
                "shader/emit/lower.rs",
                "HOST_NVIDIA.store(on, std::sync::atomic::Ordering::Relaxed);",
            ),
',
    '            (
                "shader/emit/mod.rs",
                "if matches!(first, Err(ShaderError::Unsupported { .. })) && host_is_amd() && lower::host_runs_wave64() && !host_uses_wave32() {",
            ),
',
    '            (
                "shader/emit/lower.rs",
                "resolve_host_float_bits(bits, HOST_NVIDIA.load(std::sync::atomic::Ordering::Relaxed))",
            ),
',
    '            ("shader/emit/lower.rs", "amd_switch(\"LARP_COHERENT_VIEWS\")"),
',
    '            ("shader/emit/lower.rs", "pub fn set_host_nvidia(on: bool) {"),
',
    '            (
                "shader/emit/lower.rs",
                "HOST_IS_AMD.store(on, std::sync::atomic::Ordering::Relaxed);",
            ),
',
    '            ("shader/emit/mod.rs", "_ => lower::host_is_amd(),"),
'
)
foreach ($obsoleteEntry in $obsoleteScannerEntries) {
    $vendorSource = Replace-VendorAnchor $vendorSource ($obsoleteEntry.Replace("`r`n", "`n")) ''
}
$vendorSource = Replace-VendorAnchor $vendorSource 'fn policy_violation<' 'fn policy_violations<'
$vendorSource = Replace-VendorAnchor $vendorSource ") -> Option<(usize, &'a str)> {`n        let mut previous" ") -> Vec<(usize, &'a str)> {`n        let mut violations = vec![];`n        let mut previous"
$vendorSource = Replace-VendorAnchor $vendorSource 'return Some((number, word));' 'violations.push((number, word));'
$scannerTailOld = @'
        None
    }

    #[test]
    fn policy_lint_rejects_direct_vendor_checks() {
'@
$scannerTailNew = @'
        violations
    }

    fn policy_violation<'a>(
        file: &str,
        source: &'a str,
        exceptions: &mut Vec<(&str, &str)>,
    ) -> Option<(usize, &'a str)> {
        policy_violations(file, source, exceptions).into_iter().next()
    }

    #[test]
    fn policy_lint_rejects_direct_vendor_checks() {
'@
$vendorSource = Replace-VendorAnchor $vendorSource ($scannerTailOld.Replace("`r`n", "`n")) ($scannerTailNew.Replace("`r`n", "`n"))
$vendorSource = Replace-VendorAnchor $vendorSource '        let base = Path::new(env!("CARGO_MANIFEST_DIR"));' "        let mut findings = Vec::new();`n        let base = Path::new(env!(`"CARGO_MANIFEST_DIR`"));"
$vendorSource = Replace-VendorAnchor $vendorSource 'if let Some((number, word)) = policy_violation(&file, &clean, &mut exceptions) {' 'for (number, word) in policy_violations(&file, &clean, &mut exceptions) {'
$vendorSource = Replace-VendorAnchor $vendorSource 'panic!("{file}:{number}: use crate::vendor for {word}; source: {offending}");' 'findings.push(format!("{file}:{number}: use crate::vendor for {word}; source: {offending}"));'
$vendorSource = Replace-VendorAnchor $vendorSource 'assert!(exceptions.is_empty(), "stale policy exceptions: {exceptions:?}");' 'assert!(findings.is_empty() && exceptions.is_empty(), "policy violations:\n{}\nstale policy exceptions: {exceptions:?}", findings.join("\n"));'
Set-Content -LiteralPath $vendorPath -Value $vendorSource -Encoding UTF8 -NoNewline

$requiredVendorExceptions = @(
    '("ffx.rs", "Amd,")',
    '("host.rs", "larp_shader::emit::set_host_wave_range(o1.WaveLaneCountMin, effective);")',
    '("host.rs", "larp_shader::emit::set_ps_keep_waterfall_default(is_amd && !on_wine() && no_barycentrics);")',
    '("host.rs", "larp_shader::emit::sites::set_host_no_rt(no_rt);")',
    '("ffx.rs", "Library::Amd => \"FSR\",")',
    '("ffx.rs", "Library::Amd => {")',
    '("fsr.rs", "pub fn prepare() -> Result<String, String> { prepare_for(ffx::Library::Amd) }")',
    '("fsr.rs", "pub fn ready() -> bool { ready_for(ffx::Library::Amd) }")',
    '("fsr.rs", "pub fn version() -> Option<String> { version_for(ffx::Library::Amd) }")',
    '("fsrfg.rs", "let host = crate::host::host().filter(|_| library == ffx::Library::Amd && wanted.any());")',
    '("dlss.rs", "let library = if upscaler == DITTO { crate::ffx::Library::Ditto } else { crate::ffx::Library::Amd };")',
    '("dlssfg.rs", "if made.generator == Generator::Ditto { crate::ffx::Library::Ditto } else { crate::ffx::Library::Amd },")'
)
foreach ($requiredException in $requiredVendorExceptions) {
    if (-not $vendorSource.Contains($requiredException)) {
        throw "Required exact vendor-policy scanner exception is missing from vendor.rs: $requiredException"
    }
}
foreach ($required in @('pub(crate) fn amd()', 'pub(crate) fn is_amd_id(', 'pub(crate) fn mesh_wine(', 'pub(crate) fn pack_copies(', 'fn pack_copies_for(')) {
    if (-not $vendorSource.Contains($required)) {
        throw "Required centralized vendor-policy helper is missing: $required"
    }
}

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

        Write-Host "[6a] Running the focused vendor-policy preflight before the full test suite..." -ForegroundColor Cyan
        Invoke-Checked cargo @('test','--locked','-p','larp-gpu','vendor::tests::only_vendor_module_selects_host_policy','--','--exact','--test-threads=1')
        Write-Host 'Vendor-policy preflight passed; proceeding to the complete selected Rust test suites.' -ForegroundColor Green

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
        Invoke-Checked cargo @('test','--locked','-p','larp','-p','larp-game','-p','larp-gpu','-p','larp-shader','-p','larp-hle','--','--test-threads=1')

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
    $resultPath = Join-Path $SourceRoot 'test8-build-only-result.txt'
    @(
        'Patrick Test 8 build-only validation'
        "LegacyCommit=$LegacyCommit"
        "UpstreamVodkaCommit=$UpstreamCommit"
        "UpstreamTree=$ExpectedTree"
        "CandidateSourceTree=$($ledger.source_tree)"
        "TrackedSourceFiles=$($sourceFiles.Count)"
        "VisualPatchSHA256=$((Get-FileHash $VisualPatch -Algorithm SHA256).Hash)"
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

    Write-Host 'TEST 8 BUILD-ONLY VALIDATION PASSED.' -ForegroundColor Green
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
