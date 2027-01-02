# Patrick 1.0.3 · Test 1 build and validation

Use the [Windows test menu](../README.md) to drive. This branch has its own source pin, native build, test launcher and reports. The [1.0.2 release guide](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/93d6e5d31b16f0b9710d4ccfd25ef0348cc613af/docs/release.md) remains available with the stable source.

## What the launcher downloads

1. [Dependency verification](../.github/workflows/package.yml) checks the [pinned v17.7 archive](../engine/navi.json), graphics library layout and RDNA1 preset.
2. The [runtime workflow](../.github/workflows/engine.yml) checks the submodule revision, applies the ordered patches to an isolated snapshot, then runs the selected Windows tests and builds the optimized runtime in separate jobs. The release job uploads one Actions artifact containing `Patrick-Runtime.zip`.
3. [The launcher pin](../launcher/build.json) identifies the native source commit, upstream revision, run, artifact, expiration and SHA-256 hashes. The outer archive hash comes from Actions. The build log supplies the inner archive, runtime and AMD helper hashes. Code changes after the native commit can update the launcher and guide without changing the binary.
4. The [launcher workflow](../.github/workflows/launcher.yml) checks synthetic sessions and report fixtures, downloads the exact artifact through Windows PowerShell and PowerShell 7, installs it and checks the real profile and cache paths. A Direct3D software fixture exercises PresentMon. The PowerShell 7 job also packages the desktop launcher locally, checks installation and repair, then verifies all three presets at both FSR scales. The workflow does not publish a release.

## Rebuild from source

Use Windows x64, a Visual Studio x64 Developer PowerShell with C++ tools, Windows SDK and DXC, .NET Framework 4.x, .NET 8 SDK, Git, PowerShell 7 and Rustup. Start in a clean checkout of the desired Patrick commit.

~~~powershell
git submodule update --init navi
git clone https://github.com/GPUOpen-LibrariesAndSDKs/ADLX.git adlx-sdk
git -C adlx-sdk checkout --detach 58f816d5e2d362cdd8ab6962bda0d16d0705d79f
rustup toolchain install 1.98.1 --profile minimal --component rustfmt --component clippy --target x86_64-pc-windows-msvc
$env:RUSTUP_TOOLCHAIN = '1.98.1'
pwsh -NoProfile -File .\Build-Patrick.ps1 -Phase Tests
pwsh -NoProfile -File .\Build-Patrick.ps1 -Phase Release
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Verify.ps1
pwsh -NoProfile -File .\tests\Verify.ps1
~~~

Check each command's result before continuing. Use fresh output directories. The local native bundle is **out\Release\Patrick-Runtime.zip**. A local build can carry a different revision and hashes. The test menu always verifies its pinned artifact. To check desktop packaging separately, run **.\Build-Launcher.ps1** after the Release phase. Test 1 uses the command menu for controlled save copies.

## Refresh the artifact

If the artifact expires or native inputs change, run the runtime workflow on the intended branch revision. Confirm both jobs passed and the artifact belongs to that exact commit. Update the identifiers, UTC expiry and all four hashes together. Require both Windows launcher checks to pass on the updated pin. Keep the upstream submodule, source pin and dependency digest together. Use a new cache scope when the preset or runtime becomes incompatible.

## Hardware verification

- Check a cold first run and a second preload using identical settings. Confirm a verified unchanged cache skips generation. The v17.7 streaming cache may use up to 8 GiB on eligible SSDs and reserves 10 GiB of free space. This disk cache is separate from the SharedCache geometry experiment.
- Check whether the loading notice appears only between Play and the artwork. Look for lingering panels, flicker as the phone closes, pools of light on the road, hard shadow edges and abrupt changes while turning back under a bridge. Keep a short visual recording separate from the timed runs.
- Follow the [driving sequence](../README.md#run-a-comparison). Compare complete, warmed Clean segments at the same scale. Check **workload.json** for the requested profile, actual FSR dimensions, lighting activation, skips, stalls, available memory and cache status. Review **scene-summary.csv** for frame times, display spacing and time from Present until display. A shorter Present call can accompany a longer queue. Check controls directly as well.
- Use successful Diagnostic reports to compare **sharedcache-summary.json** and **sharedcache-candidates.csv** when present. A second drive can test recurrence. Keep the visible renderer unchanged until source identity, dynamic attributes and output equivalence have been established.

## Return to 1.0.2

Exit the game and test menu. Reopen the existing 1.0.2 executable. It retains its own cache and original save. Test progress stays inside each isolated run.
