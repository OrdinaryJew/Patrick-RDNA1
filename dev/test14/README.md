# Patrick 1.0.2 · Test 14

Test 14 measures how often a native 1920×1080 drive stalls and where those stalls occur. Patrick Unified uses the same save, focus workaround, render scale and visual settings as Test 13. Each launch starts from a fresh copy of the Patrick 1.0.1 save. Test progress stays separate.

## Start on Windows

Close Patrick and the game. Keep your working 1.0.1 installation and save in place. Close OBS and the AMD Developer Panel. Keep the same graphics driver, route and camera for all three runs.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check your branch and local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test14.cmd
~~~

The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. If yours differs, use `dev\test14\Start.ps1` with `-GameExe` and the full path. Add `-Preload` for shader preparation, omit it for diagnostics, or use `-Clean` for the performance run.

Option 1 checks the package cache and Downloads, then tries the GitHub CLI when available and a short mirror request. It verifies the [pinned archive](build.json), executable, AMD sampler and source patches. No extra CLI installation is required.

### If the mirror times out or returns HTTP 504

1. Sign in to GitHub in your browser and [download the Test 14 ZIP](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51714336377/artifacts/17820996643). On the [build page](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51714336377), the artifact is named `Patrick-102-T14-ab8472c56839a27fcf870484b5d9da06c49c6026`.
2. Leave the ZIP unopened in Downloads. Browser duplicates such as ` (1).zip` are supported. If option 1 has opened the browser, wait for the download to finish and press Enter in Patrick. You can also paste the full ZIP path at that prompt. If you already returned to the menu, choose 1 again.
3. Wait for the local shader scan to finish. Patrick keeps a verified copy of the ZIP for subsequent launches. A 504 during the runtime download occurs before shader compilation and does not require clearing existing caches.

## Run in order

| Menu | Action | What to do |
|---|---|---|
| **1** | Prepare shaders | Run once. Wait for the menu to return. The scan can finish with skips. Keep the record and continue when the menu allows a drive. |
| **2** | Diagnostic | Drive the usual route. Record a manual sample and mark any geometry, lighting or pacing issues. GPU timings, Windows counters and available AMD sensors run automatically. |
| **3** | Clean | Repeat the route without extra GPU timing or AMD polling. This is the performance check. |
| **4** | AMD Profile | Repeat the drive and keep driving through frame 4,750. The AMD CLI requests one GPU trace automatically. |
| **5** | Delete shaders | After testing, review the paths and confirm only if you want to remove Test 14 shader generations. Saves, result ZIPs and downloaded packages stay in place. |
| **6** | Recover | After closing the game and recorders, collect the newest unreported Test 14 session with surviving telemetry. The ZIP is labeled `RECOVERED INCOMPLETE`. |
| **7** | Exit | Close the menu after the ZIP is ready. |

The first **480 seconds** from the first game present record automatically and include loading. At the usual checkpoint press **Ctrl+Shift+1** once using the number row. Drive for **180 seconds**. **Ctrl+Shift+0** cancels only the active manual segment. Wait for both recordings and the AMD trace if requested. Exit through the game. Keep both PowerShell windows open until packaging finishes.

Use **Ctrl+Shift** with **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Check moving cars, fences and foliage for missing triangles. Check lighting while turning and crossing bright and shaded surfaces. Press a marker as soon as you see an issue.

## What to return

Send the three Desktop ZIPs labeled **Diagnostic**, **Clean** and **AMD Profile**, plus a short note about the route and anything unusual. If time is limited prioritize the first two. Review the contents before sharing. The AMD ZIP can include application data in `Patrick T14 - AMD Profile.rgp`. The profiler searches `Documents\AMD-Developer-Tools`, redirected Documents, the AMD suite under Program Files and PATH for `RadeonDeveloperPanelCLI.exe`. Use a trusted AMD installation. A missing trace is flagged in `status.txt`. Local trace logs are under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test14\Runs\<run>\Capture`.

Recovery cannot reconstruct missing rows or recreate a clean benchmark. It skips completed reports, existing ZIPs and previous recoveries. It does not read saves or shader caches.

## Reading the measurements

- Compare **Clean** against Test 13. The diagnostic and AMD runs help explain a slowdown. They include additional instrumentation.
- Each manual segment includes `pacing.csv` with submission and display intervals, previous Present call duration, AMD trigger proximity and matched preparation costs. The peak report withholds display P99 and maximum when samples are incomplete. Proximity to a trace is a warning, not proof of a profiling stall.
- The legacy `mesh_pair128_*` wire counters now describe the four-triangle kernel. Check `QuadPct` for use and `QuadNarrowPct` for its 16-bit share. Compare time and visual quality alongside coverage. Check `flags_undeclared`, `flags_unbound` and `flags_view_rejected` before changing Final Gather. Mip burst time is part of upload work. Avoid double counting it.

- `test14-summary.csv` reports the scene, mode, measured FPS, mean, P99, peak and minimum budget margin. Only a complete clean manual drive with correct resolution and passing capture checks qualifies. The peak must be strictly below 100 ms. The stretch target is below 80 ms. The 60 ms mean and 1,024 MiB budget margin remain independent goals.
- `test14-peaks.csv` independently reconstructs raw intervals on the primary process and swap chain. It withholds verdicts for ambiguous, gapped or incomplete captures. Each manual folder includes `peak-frames.csv` for intervals at least 80 ms plus the worst frame, and `frame-bands.csv` for the median timing and sample count in each of three ranges. A blank means no reliable measurement.
- Native attribution uses Present completion time within 3 ms, consecutive successful native presents and an unchanged timing window. Preparation counters are cumulative worker time. Settling can overlap those phases. Do not add CPU, GPU and Present durations.
- `test14-paths.csv` and `test14-budget.csv` show four-triangle mesh coverage, index format, indirect compute handling, gather validation, lighting pipeline creation and preparation costs. Quad coverage is measured over ordered, nonfused candidate draws. A successful pipeline creation alone cannot establish a speedup.
- `mesh-sensitivity.csv` and `compute-sensitivity.csv` report frame-weighted GPU time, measured spans and correlation with other work on the same queue. A span can contain multiple commands. Treat partial timestamp coverage as provisional.
- `amd-cache-windows.csv` ranks peak requests and peak misses separately for supported RDF3 traces in groups of 256 samples. Partial tails remain visible but unranked. The trace covers a single capture and does not identify the shader responsible for each cache miss.

[Development log](../../docs/development-log.md#test-14-candidate) · [Runtime changes](runtime.patch)
