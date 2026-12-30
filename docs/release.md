# Patrick 1.0.2 release guide

## Release notes

The Windows desktop launcher now uses the Patrick build of Larp-Navi v17.6. Settings includes RDNA1 Optimized, Xbox Series S Native and Xbox Series X Native, with independent FSR Native AA and Quality choices. Frame generation stays off.

Patrick stores its runtime, preferences, saves, cache and session logs in `%LOCALAPPDATA%\1.0.2`. The standalone launcher can run from any folder. Replace any earlier Patrick.exe with the release download if both show version 1.0.2. Patrick can move a compatible Navi cache into the new folder and verifies it again. Previously saved games stay in place. First play checks for existing Navi progress before importing an older Patrick save.

Patrick checks the selected profile's cache before play or manual preload. An intact cache skips the temporary preparation session. The play process still creates driver objects from cached data. It waits at the menu and again during world loading. Startup can take longer, particularly after an update. New or changed pipelines can still compile. Recent graphics pipelines stay resident while Windows memory allows.

The optimized profile keeps distant sun shadows. The renderer prepares the AMD fallback lighting passes during startup, uses the scene camera when depth matches, rejects stale lighting on abrupt view changes and synchronizes mirror lighting reads. These changes require a visual check on the target card. The previous driving measurements are in the [development log](development-log.md).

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
pwsh -NoProfile -File .\Build-Launcher.ps1
~~~

Check each command's result before continuing. Each phase expects a fresh output directory. The native script builds an isolated snapshot of the pinned submodule and applies the Patrick patches in order. The launcher script embeds that native package, the worker scripts, three verified presets, source IDs and an integrity manifest. The deliverable is **out\Desktop\publish\Patrick.exe**. The matching [CI workflow](../.github/workflows/package.yml) builds from source on pull requests, main and manual runs. No Actions download or GitHub access token is needed at runtime.

## Before publishing

1. Confirm native tests, both Windows PowerShell hosts, the Direct3D software capture, package installation and all six profile/scale combinations passed for the exact revision. The Windows fixtures use no game data.
2. On the RX 5500 XT, verify **Preload shaders and pipelines** twice with identical settings. The first may open the temporary menu. A second successful check should skip generation. No save should change during either check.
3. Enable **Record performance benchmark**, with geometry diagnostics off. Launch the optimized profile at Native AA. Wait through both loading phases. Drive the industrial route past the elevated conveyor, intersection and highway ramp. Turn around under the same structures and check distant shadows, rapid changes of direction and mirror lighting. Use **Ctrl+Shift+1** at the checkpoint for three minutes. **Ctrl+Shift+0** cancels. The opening eight minutes record automatically.
4. Exit normally. Inspect the Desktop ZIP. Compare the profile, menu and world evidence in workload.json, cache-after.json, pipeline drop windows, shadow skips, exact FSR sizes and frame times. Investigate any host failures, early world entry or visible regressions. Repeat the same route warm. Record a separate video if needed. Benchmark without OBS.
5. Verify the previous save was copied once, new progress survives restart, and switching profiles does not overwrite it. Confirm stock Series S uses its own cache. Series X can exceed an 8 GB VRAM budget. Check it on suitable hardware before making performance claims.
6. After approval and merge, use the green build for the exact main revision. Retain its source commit, submodule, notices and SHA-256. The GitHub release tag is **v1.0.2**. Attach only the extracted **Patrick.exe**. Compare its SHA-256 to the build log and GitHub asset digest. Packaging never tags or publishes automatically.

## Rollback

Keep the previous release available. The Navi installation, saves and caches are separate from 1.0.1. Reopening the old executable uses the previous save state. Progress made under Navi stays in its own directory. Back up both save directories before moving any data manually.
