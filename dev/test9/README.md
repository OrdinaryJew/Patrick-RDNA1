# Patrick 1.0.2 · Test 9

Keep native 1920×1080 and the Test 8 lighting and focus settings. The first goal is 15 rendered FPS through the busiest part of the drive with at least 1,024 MiB below the local GPU budget. The stretch goal is 20 FPS. [Test 8 results and Test 9 design](../../docs/development-log.md#test-8-results).

| Menu | Profile | Compare against | What to watch |
|---|---|---|---|
| 2 | PatrickFlow | Test 8 Core | Shared mesh, ambient resolve, pipeline and streaming changes. Check traffic, distant buildings, focus and shadows. |
| 3 | PatrickTile | Flow | Paired 256-face mesh processing. Look for missing triangles, holes or flickering silhouettes. |
| 4 | PatrickBoost | Flow | Change compiler settings on three compute programs with the standard Flow mesh path. Check lighting in motion. |

## Start on Windows

Keep your working Patrick 1.0.1 installation and launcher save. Close Patrick, the game and OBS. No old reports or shader folders are required. Keep enough disk space for three independent local builds, runtime folders and reports. Open Windows PowerShell in your existing checkout.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Could not switch branches.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test9.cmd
~~~

1. Choose **G** only if the game is outside Desktop\GTA VI Game Files\game_scarlett_master.exe. Each run starts with a new copy of the launcher save. Progress stays in the isolated run folder.
2. Choose **1** once. The first run downloads the [pinned candidate](build.json) and [Intel PresentMon 2.6.0](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) into Patrick's Test 9 Packages folder and verifies SHA-256. No separate profiler installation or driver change is required. Each profile displays activity and progress. Wait for all three to finish. Review any skipped variants or driver errors. **8** prepares a single profile.
3. Choose **2** for PatrickFlow. The first eight minutes record automatically, including loading. At the normal driving checkpoint press **Ctrl+Shift+1** once. Drive the same route for five minutes. Include the usual busy intersection and highway. Wait for the double tone, then exit normally and let Patrick finish writing the Desktop ZIP. **Ctrl+Shift+0** cancels only the current manual capture.
4. Check the Desktop report. In `resolution.csv`, FirstInternal, Internal and Output must be 1920x1080 with FirstQueryPin and Matched both True. If the game crashes, shows mixed sizes or becomes unplayable, stop and share the partial ZIP. There is no need to force a drive at 5 FPS.
5. Repeat the same drive with **3** PatrickTile then **4** PatrickBoost. Match vehicle, camera, weather and traffic as closely as possible. Keep OBS closed until the game exits. Use **6** to compare extracted Desktop folders. Keep the ZIPs for analysis.
6. Repeat the promising profile using **5** and its profile number. This turns off GPU timestamps and optional Windows polling. PresentMon and essential native counters remain active. For a release decision, repeat the clean run and compare the same route across sessions.

All three inherit Patrick Render's shadow atlas and ambient lighting work, the focus workaround, texture setting and native scale from the first size query. Frame generation and upscaling are off. Inspect signs, rails, traffic and thin edges on turns. Check bridge shadows and lighting from both directions. Aim, engage focus, turn and disengage. The focus workaround can suppress other edge effects.

## Mark issues

Use **Ctrl+Shift** plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for a hitch. If a key conflicts, read the recorder warning. For deeper resource tracing, run a separate short reproduction after the timed drives. Replace Camera with Aim, Mixed or Mission as needed.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test9\Start.ps1 -Trial PatrickFlow -Scene Camera
~~~

## Shader preparation and recovery

A preload scans local containers and builds a fresh profile directory. It covers base, unpromoted, applicable pixel quad, mesh index, standalone vertex and supported depth layouts. Only validated text identities and startup counters may follow a previous generation. No Test 5–8 ZIPs, driver cache imports or other profile's compiled files are used. The candidate includes its required runtime shader replacements. The graphics driver still manages its own internal caches.

Check `patrick-preload.txt` for `Patrick local` container and mesh counts. The historical request count can legitimately be zero on a cold run. Check `shader-summary.csv` for misses at startup and world entry. A pipeline can combine shaders with live render state, vertex layouts or formats first seen in play. Pipeline count growth alone cannot tell us how many shaders are missing. A later preload can use that profile's recorded identities while recompiling from local sources.

Every new preparation consumes disk space. Patrick switches to a generation only after the scan succeeds. Older generations stay under Test9\Caches until cleanup. **7** previews the marked Test 9 cache folders. To remove selected Test 9 caches after testing, close the game and use the confirmation prompts below. Removing Packages requires a new download. Removing a profile requires another preload.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test9\Clear-Caches.ps1 -Delete
~~~

If the download mirror fails, download the exact Patrick-102-T9 artifact from the run linked in the development log into Downloads. Keep the original ZIP name. Reopen the menu. Patrick verifies the archive, executable, patch chain and release installation. The artifact is time limited. A cached verified package can still be used locally.

## Reading the evidence

- Start with `status.txt`, `resolution.csv`, `test9-summary.csv` and `test9-evidence.csv`. For driving, compare WindowsAt15And1GiB and WindowsAt20And1GiB against JointWindows. Each ten-second window must meet both targets at once. UnmeasuredWindows counts full windows lacking usable data. A negative minimum margin means usage exceeded the local budget. Compare like-for-like manual segments and check timing coverage. Keep automatic startup results separate.
- `pipeline-readiness.csv` separates shader generation from priority pipeline readiness. The 58 route identifiers are metadata. They can prioritize matching local states without importing compiled binaries. A successful scan can still report partial coverage. Keep the full log if a scan fails.
- Each profiled segment includes `dispatch-costs.csv` for the four tracked programs. Indirect parts represent host submissions. Actual GPU group counts can differ. A zero paired count on Tile needs investigation before interpreting a speed difference.
- With at least six complete windows, `slow-vs-fast.csv` compares the slowest third with the fastest. Inspect `bottleneck-windows.csv` for individual windows. CPU recording and GPU work overlap. Compute includes its individual passes. Blanks indicate missing data.
- `gpu-hotspots.csv` ranks individual programs by the change in frame-weighted cost between the most and least expensive thirds of GPU intervals. These groups use main GPU time independently of the FPS windows. A higher cost can mean more visible objects or more work per object. Check interval counts and timing status.
- During preparation, one console row shows progress, elapsed time and inactivity. Detailed worker text goes to the log. Redirected sessions use periodic lines. Avoid resizing the console during a scan.
