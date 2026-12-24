# Patrick 1.0.2 • Test 12

One Patrick Unified configuration at native 1920×1080. Keep Patrick 1.0.1 installed with your usual save. Each launch copies its save into a separate run directory. Close the game, launcher, OBS and AMD Developer Panel before testing. Keep the same driver and game settings for all runs.

## Start

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test12.cmd
~~~

The default executable is under Desktop\GTA VI Game Files\game_scarlett_master.exe. For a custom location the Start.ps1 entry point still accepts -GameExe. The [manifest](build.json) identifies the Windows candidate. If the mirror fails, save the original Patrick-102-T12 ZIP from [GitHub Actions](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51390648583) in Downloads without renaming it or unpacking it. Retry option 1 before the artifact expires.

| Choice | Action |
|---|---|
| 1 | Prepare shaders locally once. Check the preload summary and wait for Prepared. |
| 2 | Diagnostic drive with PresentMon, Patrick GPU timestamps, Windows counters and ADLX where supported. |
| 3 | Clean drive with PresentMon. Detailed GPU timing and ADLX polling are off. |
| 4 | AMD Profile drive with automatic CLI discovery, driver counters and a single trace requested at frame 4750. |
| 5 | Confirm deletion of local shader generations and associated preload records for Test 12 Patrick Unified builds. Keeps saves, other tests, packages and results. Run 1 again before playing. |
| 6 | Exit. |

## Drive and collect

During each drive let the game load, then press **Ctrl+Shift+1** once at the usual checkpoint using the number row. Follow the same route for 180 seconds. **Ctrl+Shift+0** cancels that manual recording. The first 480 seconds from presentation record independently, including loading. Stay until both finish. Exit normally and wait for the Desktop ZIP. A missed or incomplete capture is useful for diagnosis.

Press Ctrl+Shift plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for a hitch. Check road surfaces, foliage, vehicles and shadows during turns. Watch for stretched triangles or disappearing geometry when draw sizes change.

Option 4 searches Documents\AMD-Developer-Tools recursively, the equivalent redirected Documents location, Program Files\AMD\Radeon Developer Tool Suite and PATH for RadeonDeveloperPanelCLI.exe. Keep only trusted [AMD tools](https://gpuopen.com/tools/) there. Close existing CLI and panel sessions first. No trace hotkey is needed. The trigger counts frames from launch. Change it with -RgpFrame on Start.ps1 together with -RgpCli if the camera is in the wrong place.

Keep three Desktop ZIPs, labeled Diagnostic, Clean and AMD Profile. The last includes **Patrick T12 - AMD Profile.rgp** when captured. The raw trace can contain application data. Review it before sharing. If missing, inspect status.txt and the matching local Capture directory under %LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test12\Runs. Keep rgp.err and rgp.out for troubleshooting.

## Read the evidence

- Use test12-summary.csv for the 60 ms mean, P99, peak and minimum budget margin. Only a complete clean drive with verified resolution, coverage and mesh checks qualifies. Recheck a fast run that loses geometry.
- test12-budget.csv includes narrow-format coverage, predicted direct index payload savings, argument resource counts and avoided transitions. Indirect counts indicate submissions. The direct byte estimate excludes indirect traffic and does not measure physical bandwidth or freed VRAM.
- compute-sensitivity.csv weights complete GPU intervals by rendered frames. The slope estimates how many milliseconds the program gained per 10 ms increase in main queue duration. The program contributes to the total, so correlation alone cannot establish causation. Retain TimingStatus when comparing.
- amd-cache-counters.csv uses request-weighted totals from supported uncompressed RDF3 derived counters. It covers one trace. Unsupported layouts keep the raw file and a warning. amd-windows.csv joins AMD sensors with the manual driving windows.
- test12-pipeline.csv tracks priority demand and cold checks. Check test12-evidence.csv for mesh misses and repeated shader errors separately.
