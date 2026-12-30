# Patrick 1.0.2 · Test 11

One profile, **Patrick Unified**, combines the Test 11 changes. All runs request native 1920×1080 from the first size query. Frame generation and upscaling stay off. Keep Patrick 1.0.1 installed with the usual save. Close the launcher, game and OBS. No older test cache or results archive is required.

## Run on Windows

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and any local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Could not update the checkout.' }
.\Patrick-Test11.cmd
~~~

1. If needed, choose **G** to select the game executable. The default is Desktop\GTA VI Game Files\game_scarlett_master.exe.
2. Choose **1** once. Patrick verifies the Windows candidate and PresentMon 2.6.0 and builds shaders locally. The status row can show scanning or waiting before a percentage is available. Check any partial scan warnings. A failed preparation leaves the previous active generation selected.
3. Choose **2**. The first eight minutes record automatically from the first game present. At the usual checkpoint press **Ctrl+Shift+1** once. Drive the same route for **180 seconds**. Wait for the completion tones. **Ctrl+Shift+0** cancels only the current manual recording.
4. Mark issues with **Ctrl+Shift** and **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for a hitch. Inspect thin edges, bridges, traffic, shadows, texture arrival and focus in motion.
5. Exit normally and keep the Desktop ZIP. Check `status.txt` and `resolution.csv` for a clean exit, FirstQueryPin and Matched true, and all three sizes at 1920x1080. Send the partial ZIP if it crashes. A fresh copy of the launcher save is used for each run.
6. **5** repeats the same profile without detailed GPU timing or ADLX. **6** compares manual captures from this build in Desktop folders. Compare matching routes and measurement modes. **7** previews only Test 11 caches.

If the mirror fails, download the original Patrick-102-T11 archive from the [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51375101531) to Downloads. Leave the filename and ZIP intact. Retry **1**. The [manifest](build.json) pins the archive, runtime and AMD helper. CI artifacts expire. The launcher installation stays unchanged.

## How to judge this drive

The driving threshold is an arithmetic mean of **60 ms or less** between presents, about **16.67 FPS** at steady pacing. Run **2** first and **5** second on the same route. Close OBS and profiling tools before both. Only a complete clean run with good coverage, mesh checks and native size can qualify. The independent memory goal is at least 1,024 MiB below the local DXGI budget throughout the measured samples. Check image quality separately.

- `test11-summary.csv` lists manual drives, the mean gate, peak, P99, slow windows and minimum margin. `test11-budget.csv` separates windows meeting the mean from windows where every interval passed.
- `mean-windows.csv` and `peak-windows.csv` rank the same ten-second intervals by sustained cost and spikes. Match the start second with `bottleneck-windows.csv`. The reduction in resource transition records counts two transitions per merged output or index slice. A transition count cannot tell us milliseconds saved.
- `test11-pipeline.csv` reports session priority activity. `test11-evidence.csv` reports per-segment counters. If a final numeric row is incomplete the report discards it, records a warning and leaves the source log untouched.
- The automatic opening capture includes loading. Keep it separate from the checkpoint drive.

## AMD capture

**2** automatically starts the packaged Patrick AMD sampler with PresentMon. This uses [AMD ADLX](https://github.com/GPUOpen-LibrariesAndSDKs/ADLX/tree/58f816d5e2d362cdd8ab6962bda0d16d0705d79f) under the bundled MIT license. The driver supplies the system ADLX DLL. No separate SDK is required. `amd-adlx.csv` samples each enumerated adapter about once a second, including usage, clocks, edge and hotspot temperature, power, fan speed and VRAM where supported. `amd-windows.csv` joins samples to complete manual windows with counts per adapter. Missing values stay blank. Driver VRAM and local budget figures measure different things. The helper stops on the capture stop signal, parent exit or a four-hour sample limit. Exit codes in `amd-status.txt` include 3 for missing DLL, 4 for initialization, 5 for device or service discovery, 6 for output and 7 for no samples. PresentMon runs independently.

**P** launches an optional separate [Radeon GPU Profiler](https://gpuopen.com/rgp/) capture. Install the official AMD suite with [RadeonDeveloperPanelCLI.exe](https://gpuopen.com/manuals/rdp_manual/radeon_developer_panel_cli/). Close the graphical panel. Select P, supply the trusted CLI path if it is outside PATH, then press Enter for frame 5000. Drive on the same schedule. The CLI starts before the game and requests one frame with counters and a low trace buffer. No hotkey is required. The trigger is an absolute frame number, independent of the checkpoint. Adjust it if the trace lands in loading or after your route. Driver support and tracing overhead vary.

Exit normally. Patrick prints the separate `Patrick.rgp` location under the run's Capture folder. Review traces before sharing. If a trace fails, inspect `rgp.err`, `rgp.out` and `amd-status.txt`. These raw trace files stay local. Skip this optional pass if your driver or installed tools lack CLI support. Patrick does not change clock settings or install drivers.
