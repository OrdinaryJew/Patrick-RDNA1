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
# Build a pristine snapshot, including unmodified Navi translation, shader and presentation code.
git -C $source archive --format=tar -o "$work\source.tar" $actual
Assert-Exit 'Source snapshot'
tar.exe -xf "$work\source.tar" -C $work
Assert-Exit 'Extract snapshot'
Push-Location $work
try {
    # git apply may silently skip diff --git paths when invoked below the parent checkout.
    git init -q
    Assert-Exit 'Initialize isolated snapshot'
    foreach ($patch in 'branding','geometry') {
        git apply --no-index --whitespace=error "$root\engine\$patch.patch"
        Assert-Exit $patch
    }
    foreach ($pair in @(
        @('crates/larp-gpu/src/lib.rs','mod geometry;'),
        @('crates/larp-gpu/src/mesh_emu.rs','crate::geometry::batch('),
        @('apps/larp/src/main.rs','name = "PatrickRuntime"'),
        @('crates/larp-gpu/src/host.rs',' | Patrick {fps')
    )) {
        if (!(Select-String -SimpleMatch -Quiet -Path $pair[0] -Pattern $pair[1])) { throw "Unpatched $($pair[0])" }
    }
    Copy-Item "$root\engine\geometry.rs" crates\larp-gpu\src\geometry.rs
    $env:CARGO_TARGET_DIR = Join-Path $work target
    $env:RUSTFLAGS = '-C target-cpu=x86-64-v3'
    $env:LARP_BUILD = 'Patrick-1.0.2-T63-amd'
    $env:LARP_COMMIT = $rev
    rustc --edition=2024 --test "$root\engine\geometry.rs" -o geometry-tests.exe
    Assert-Exit 'Geometry test build'
    .\geometry-tests.exe
    Assert-Exit 'Geometry tests'
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe /out:Profile.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll launcher\LarpNaviCore.cs "$root\engine\Profile.cs"
    Assert-Exit 'Navi selector'
    .\Profile.exe "$payload\preset"
    Assert-Exit 'RDNA1 contract'
    if ($Phase -eq 'Tests') {
        $driver = cargo test --locked -p larp-gpu --lib legacy_windows_blobs_are_ignored_and_incomplete_identity_reuses_only_memory
        $driver | Write-Host
        if (!($driver -match 'ignored_and_incomplete_identity_reuses_only_memory .* ok')) { throw 'No driver test ran' }
        Assert-Exit 'Driver scoping'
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
    Compress-Archive -Path "$payload\*" -DestinationPath "$work\Patrick-Navi.zip"
    Write-Host "PATRICK_BUNDLE=$((Get-FileHash "$work\Patrick-Navi.zip").Hash)"
} finally { Pop-Location }
