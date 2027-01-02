# Run from a Windows x64 Developer PowerShell with Rust 1.98.1 and the MSVC SDK.
[CmdletBinding()]
param([ValidateSet('Tests','Release')][string]$Phase='Release',
      [string]$Adlx="$PSScriptRoot\adlx-sdk")
$ErrorActionPreference = 'Stop'
function Assert-Exit([string]$Step) { if ($LASTEXITCODE -ne 0) { throw "$Step failed with $LASTEXITCODE" } }
$root = $PSScriptRoot
$pin = Get-Content "$root\engine\navi.json" -Raw | ConvertFrom-Json
$source = Join-Path $root navi
if (!(Test-Path "$source\Cargo.lock")) { throw 'Initialize the pinned submodule with git submodule update --init navi' }
$actual = git -C $source rev-parse HEAD
if ($actual -ne $pin.commit) { throw 'Unexpected Navi checkout' }
$rev = git -C $root rev-parse HEAD
Assert-Exit 'Patrick revision'
$work = Join-Path $root "out\$Phase"
if (Test-Path $work) { throw "Use a fresh build directory. Already present at $work" }
$payload = "$work\payload"
[void][IO.Directory]::CreateDirectory($payload)
# Start from a clean pinned snapshot. Changes below stay inside the build folder.
git -C $source archive --format=tar -o "$work\source.tar" $actual
Assert-Exit 'Source snapshot'
tar.exe -xf "$work\source.tar" -C $work
Assert-Exit 'Extract snapshot'
Push-Location $work
try {
    # git apply may silently skip diff --git paths when invoked below the parent checkout.
    git init -q
    Assert-Exit 'Initialize isolated snapshot'
    foreach ($patch in 'branding','geometry','fsr','preload','compute','render','lighting','readiness','continuity','labels') {
        git apply --no-index --whitespace=error "$root\engine\$patch.patch"
        Assert-Exit $patch
    }
    # Only translate displayed labels. Preserve backend IDs, environment
    # names, settings file keys and upstream attribution.
    foreach ($locale in Get-ChildItem locales -Filter *.json -File) {
        $original = [IO.File]::ReadAllText($locale.FullName)
        $localized = [regex]::Replace($original, '(?m)^(\s*"[^"]+":\s*")(.+)("[,]?\s*)$', {
            param($match)
            $value = $match.Groups[2].Value.Replace('LARPCITY','PATRICK').Replace('larp.exe','PatrickRuntime.exe')
            $value = $value -ireplace '(?<![\w./-])larp(?![\w./-])','Patrick'
            $match.Groups[1].Value + $value + $match.Groups[3].Value
        })
        if ($localized -notmatch '"look.title":\s*"[^"]*PATRICK') { throw "Missing Patrick title in $locale" }
        [void]($localized | ConvertFrom-Json -AsHashtable)
        if ($localized -notmatch '"look.default.layer_name":\s*"[^"]*Patrick' -or
            !$localized.Contains('"look.fg_backend.larp"')) { throw "Incomplete Patrick labels in $locale" }
        [IO.File]::WriteAllText($locale.FullName,$localized)
    }
    foreach ($pair in @(
        @('crates/larp-gpu/src/ambient.rs','Patrick tiled lighting active'),
        @('crates/larp-gpu/src/pipeline/make.rs','Patrick loading notice'),
        @('crates/larp-gpu/src/fsr.rs','Patrick FSR view discontinuity'),
        @('crates/larp-gpu/src/lib.rs','mod geometry;'),
        @('crates/larp-gpu/src/host.rs','sample.completed();'),
        @('crates/larp-gpu/src/draw.rs','patrick_program:'),
        @('crates/larp-gpu/src/mesh_emu.rs','crate::static_gen::capture('),
        @('crates/larp-gpu/src/mesh_emu.rs','Patrick PREP reuse'),
        @('crates/larp-gpu/src/host.rs','crate::mesh_emu::defer_raster_state('),
        @('crates/larp-gpu/src/pipeline/make.rs','input_held = holding_input()'),
        @('crates/larp-gpu/src/pipeline/blobs.rs','fn preload_counts()'),
        @('crates/larp-gpu/src/ambient.rs','pub(crate) fn patrick_warm_lighting()'),
        @('crates/larp-gpu/src/pipeline/make.rs','fn patrick_drain_ready('),
        @('crates/larp-gpu/src/mesh_emu.rs','crate::geometry::batch('),
        @('crates/larp-gpu/src/fsr.rs','Patrick FSR ok'),
        @('apps/larp/src/main.rs','name = "PatrickRuntime"'),
        @('crates/larp-gpu/src/host.rs',' | Patrick {fps')
    )) {
        if (!(Select-String -SimpleMatch -Quiet -Path $pair[0] -Pattern $pair[1])) { throw "Unpatched $($pair[0])" }
    }
    Copy-Item "$root\engine\geometry.rs" crates\larp-gpu\src\geometry.rs
    Copy-Item "$root\engine\static_gen.rs" crates\larp-gpu\src\static_gen.rs
    $env:CARGO_TARGET_DIR = Join-Path $work target
    $env:RUSTFLAGS = '-C target-cpu=x86-64-v3'
    $env:LARP_BUILD = 'Patrick-1.0.3-T1-amd'
    $env:LARP_COMMIT = $rev
    rustc --edition=2024 --test "$root\engine\geometry.rs" -o geometry-tests.exe
    Assert-Exit 'Geometry test build'
    .\geometry-tests.exe
    Assert-Exit 'Geometry tests'
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe /out:Profile.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll launcher\LarpNaviCore.cs "$root\engine\Profile.cs"
    Assert-Exit 'Navi selector'
    # Use the tuned INI shipped in the same release. The selector on a blank
    # directory alone only writes picture keys and misses the RDNA1 overrides.
    $url = "https://github.com/$($pin.repository)/releases/download/$($pin.tag)/$($pin.archive)"
    curl.exe -q -fLsS --retry 3 --proto '=https' --proto-redir '=https' $url -o profile.zip
    Assert-Exit 'Navi preset download'
    if ((Get-FileHash profile.zip).Hash -ne $pin.sha256) { throw 'Unexpected Navi dependency archive' }
    $zip = [IO.Compression.ZipFile]::OpenRead("$work\profile.zip")
    try {
        $entries = @($zip.Entries | Where-Object { $_.Name -eq 'settings.rdna1.ini' })
        if ($entries.Count -ne 1) { throw 'Missing or ambiguous RDNA1 preset' }
        [void][IO.Directory]::CreateDirectory("$payload\preset")
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0], "$payload\preset\settings.ini")
    } finally { $zip.Dispose() }
    .\Profile.exe "$payload\preset"
    Assert-Exit 'Three Navi profile contracts'
    if (!$env:LARP_FFX_DIR) { & .\tools\fetch-ffx.ps1 }
    if ($Phase -eq 'Tests') {
        $driver = cargo test --locked -p larp-gpu --lib legacy_windows_blobs_are_ignored_and_incomplete_identity_reuses_only_memory
        Assert-Exit 'Driver scoping'
        $driver | Write-Host
        if (!($driver -match 'ignored_and_incomplete_identity_reuses_only_memory .* ok')) { throw 'No driver test ran' }
        cargo test --locked -p larp-gpu --lib fsr::history::tests
        Assert-Exit 'Temporal history tests'
        cargo test --locked -p larp-gpu --lib static_gen::tests
        Assert-Exit 'Static generation tests'
        cargo test --locked -p larp-gpu --lib preload -- --test-threads=2
        Assert-Exit 'Preload tests'
        cargo test --locked -p larp-gpu --lib ambient::tests:: -- --test-threads=2 --skip v100_ambient_pipeline_test --skip mirror_pass_shaders_compile_and_match_roles
        Assert-Exit 'Lighting tests'
        cargo test --locked -p larp-gpu --lib mesh_emu -- --test-threads=2
        Assert-Exit 'Mesh emulation tests'
        cargo test --locked -p larp --bin larp -- --test-threads=2
        Assert-Exit 'Runtime tests'
        return
    }
    $adlxSha = git -C $Adlx rev-parse HEAD
    if ($adlxSha -ne '58f816d5e2d362cdd8ab6962bda0d16d0705d79f') { throw 'Unexpected ADLX checkout' }
    cl.exe /nologo /std:c++17 /EHsc /O2 /MT "/I$Adlx\SDK\Include" "$root\tools\PatrickAmd.cpp" /Fe:PatrickAmd.exe
    Assert-Exit 'ADLX sampler'
    .\PatrickAmd.exe --self-test
    Assert-Exit 'ADLX sampler test'
    Copy-Item PatrickAmd.exe $payload
    Copy-Item "$Adlx\LICENSE" "$payload\ADLX-LICENSE.txt"
    cargo build --locked --release -p larp
    Assert-Exit 'Navi build'
    Copy-Item target\release\larp.exe "$payload\PatrickRuntime.exe"
    Copy-Item target\shader-replace "$payload\shader-replace" -Recurse
    if (!(Get-ChildItem "$payload\shader-replace" -Recurse -File)) { throw 'Missing replacement shaders' }
    Copy-Item LICENSE,CREDITS.md $payload
    "Patrick=$rev`nNavi=$actual`nCPU=x86-64-v3`nLTO=fat`nCodegenUnits=1" | Set-Content "$payload\source.txt" -Encoding ASCII
    Write-Host "PATRICK_RUNTIME=$((Get-FileHash "$payload\PatrickRuntime.exe").Hash)"
    Write-Host "PATRICK_AMD=$((Get-FileHash "$payload\PatrickAmd.exe").Hash)"
    Compress-Archive -Path "$payload\*" -DestinationPath "$work\Patrick-Runtime.zip"
    Write-Host "PATRICK_BUNDLE=$((Get-FileHash "$work\Patrick-Runtime.zip").Hash)"
} finally { Pop-Location }
