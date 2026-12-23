# Patrick 1.0.2 · Test 8

The question for this test is whether the RX 5500 XT can keep the lighting and fine geometry you liked in PatrickRender while driving at native 1920×1080 with at least 1,024 MiB of local budget left. Aim for 15 rendered FPS in every full ten-second window and work toward 20 FPS. These are hardware targets.

## Start on Windows

Keep your working Patrick 1.0.1 installation and launcher save. Close Patrick, the game and OBS. No old reports or shader folders are required. Keep enough disk space for three independent local builds, runtime folders and reports. Open Windows PowerShell in your existing checkout.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Could not switch branches.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test8.cmd
~~~

1. Choose **G** only if the game is outside Desktop\GTA VI Game Files\game_scarlett_master.exe. Each run starts with a new copy of the launcher save. Progress stays in the isolated run folder.
2. Choose **1** once. The first run downloads the [pinned candidate](build.json) and [Intel PresentMon 2.6.0](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) into Patrick's Test 8 Packages folder and verifies SHA-256. No separate profiler installation or driver change is required. Each profile displays activity and progress. Wait for all three to finish. Review any skipped variants or driver errors. **8** prepares a single profile.
3. Choose **2** for PatrickCore. The first eight minutes record automatically, including loading. At the normal driving checkpoint press **Ctrl+Shift+1** once. Drive the same route for five minutes. Include the usual busy intersection and highway. Wait for the double tone, then exit normally and let Patrick finish writing the Desktop ZIP. **Ctrl+Shift+0** cancels only the current manual capture.
4. Check the Desktop report. In `resolution.csv`, FirstInternal, Internal and Output must be 1920x1080 with FirstQueryPin and Matched both True. If the game crashes, shows mixed sizes or becomes unplayable, stop and share the partial ZIP. There is no need to force a drive at 5 FPS.
5. Repeat the same drive with **3** then **4**. Match vehicle, camera, weather and traffic as closely as possible. Keep OBS closed until the game exits. Use **6** to compare extracted Desktop folders. Keep the ZIPs for analysis.
6. Repeat the promising profile using **5** and its profile number. This turns off GPU timestamps and optional Windows polling. PresentMon and essential native counters remain active. For a release decision, repeat the clean run and compare the same route across sessions.

| Menu | Profile | What changes |
|---|---|---|
| 2 | PatrickCore | Baseline with selective shadow pipeline retention when memory permits |
| 3 | PatrickLean | Same visual settings, retains only drawn graphics pipelines at preload |
| 4 | PatrickTune | Core with a different compiler policy for ScreenProbes ActivateRays only |

All three inherit Patrick Render's shadow atlas and ambient lighting work, the focus workaround, texture setting and native scale from the first size query. Frame generation and upscaling are off. Inspect signs, rails, traffic and thin edges on turns. Check bridge shadows and lighting from both directions. Aim, engage focus, turn and disengage. The focus workaround can suppress other edge effects.

## Mark issues

Use **Ctrl+Shift** plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for a hitch. If a key conflicts, read the recorder warning. For deeper resource tracing, run a separate short reproduction after the timed drives. Replace Camera with Aim, Mixed or Mission as needed.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test8\Start.ps1 -Trial PatrickCore -Scene Camera
~~~

## Shader preparation and recovery

A preload scans local containers and builds a fresh profile directory. It covers base, unpromoted, applicable pixel quad, mesh index, standalone vertex and supported depth layouts. Only validated text identities and startup counters may follow a previous generation. No Test 5–7 ZIPs, driver cache imports or other profile's compiled files are used. The candidate includes its required runtime shader replacements. The graphics driver still manages its own internal caches.

Check `patrick-preload.txt` for `Patrick local` container and mesh counts. The historical request count can legitimately be zero on a cold run. Check `shader-summary.csv` for misses at startup and world entry. A pipeline can combine shaders with live render state, vertex layouts or formats first seen in play. Pipeline count growth alone cannot tell us how many shaders are missing. A later preload can use that profile's recorded identities while recompiling from local sources.

Every new preparation consumes disk space. Patrick switches to a generation only after the scan succeeds. Older generations stay under Test8\Caches until cleanup. **7** previews the marked Test 8 cache folders. To remove selected Test 8 caches after testing, close the game and use the confirmation prompts below. Removing Packages requires a new download. Removing a profile requires another preload.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test8\Clear-Caches.ps1 -Delete
~~~

If the download mirror fails, download the exact Patrick-102-T8 artifact from the run linked in the development log into Downloads. Keep the original ZIP name. Reopen the menu. Patrick verifies the archive, executable, patch chain and release installation. The artifact is time limited. A cached verified package can still be used locally.

## Reading the evidence

- `status.txt`, `resolution.csv` and `test8-summary.csv` distinguish diagnostics, incomplete runs and clean manual results. The first eight minutes never substitute for a manual drive. Negative headroom means the local budget was exceeded.
- `bottleneck-windows.csv` links PresentMon timing percentiles, native counter changes, minimum headroom, GPU stage costs and optional Windows memory and I/O samples. Intersecting GPU intervals are weighted by frame count and time overlap. The pass 39 cost per call is an estimate. Inspect coverage before attributing a hitch. Timings can overlap, and individual compute passes are already part of compute time.
- `session-counters.csv` includes startup work. Compare pipeline admissions, build time, cold binds, first-use readiness, shader misses, pressure and mesh limits with the manual window deltas. Build worker time can overlap rendering. Detailed face counts require GPU profiling.
- `hardware.csv` samples approximately every four seconds. Process GPU memory aggregates Windows instances and differs from local DXGI budget usage. CPU percent sums across cores. Page faults include soft faults. Empty readings mean unavailable. No hardware occupancy, cache-hit or memory bandwidth measurement is implied.
- Use event windows and binding traces to locate visual problems. A matched video or screenshot is still needed to judge image quality. Review reports before sharing since local file paths and system information may appear.
