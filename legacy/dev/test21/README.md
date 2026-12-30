# Patrick 1.0.2 · Test 21

[Driving results and implementation](../../docs/development-log.md#test-20-driving-results) · [Build identity](build.json) · [Native patch](runtime.patch)

Test 21 measures whether the renderer can improve on the **84.53 ms** Clean drive with generated layouts on and triangle reuse off. Keep the same driver, launch save, route, direction and native 1920×1080 settings. Keep OBS and Radeon Developer Panel closed. Install Patrick 1.0.1 and configure the local game and save first.

## Update and prepare

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and any local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test21.cmd
```

Keep Test 20 in place. **Back up any results you only have in the old local Test 20 folder.** After successful migration the preparer can remove the entire owned `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test20` folder, including packages and completed local run copies. The launcher save and Desktop ZIPs live outside that folder. Unknown folders, redirected paths and unfinished recordings can defer cleanup.

Choose **1 once**. Accept the verified download if prompted. Let it return to the menu. When the game, driver, build, catalogue and required inventory still match, Patrick can move the cache using the previous verification receipt. A changed inventory can trigger deeper verification or incremental repair. Keep the window open. The quick check uses file names, sizes and timestamps and cannot detect every same-size edit with a preserved timestamp. The driver checks its own cache entries during replay. A skipped unsupported variant can coexist with a completed preload. If it still says preload required, keep the error message and leave both caches intact.

## Three drives in order

| Option | What it records | What to watch |
|---|---|---|
| **2 · Diagnostic** | GPU timings, sensors and recurring mesh inputs | Roads, foliage, shadow edges, light transitions, focus and missing objects |
| **3 · Clean** | Primary timing run with detailed GPU profiling off | Frame pacing, long stalls and VRAM headroom |
| **4 · AMD Profile** | Five minutes of hardware telemetry and frame data, with no raw trace | Let the window finish even after the manual recording ends |

For each drive, let pipeline replay finish and enter the same game save. At the usual checkpoint press **Ctrl+Shift+1** once. Drive for three minutes along the same route. **Ctrl+Shift+0** cancels a mistake. The first eight minutes are captured automatically, including loading. In option 4 the five-minute window starts on sustained geometry activity. Start the manual drive promptly so it fits, ideally within the first two minutes of the window. Wait for three low tones or the completion message and let both the opening and manual recordings finish. Exit the game normally and leave PowerShell open until the Desktop ZIP appears. Send the three ZIPs and mention any detour, stall or visual change. Use **5** to recover an interrupted recording.

An extra **3** on the same route is the most useful repeat. Option **6** disables both generated layouts and triangle reuse, **7** turns triangle reuse on with generated layouts, and **8** exits. **Skip 9 for routine testing.** It requests an optional Radeon GPU Profiler snapshot at frame 6400 with hardware breadcrumbs and can hang the GPU. The trace can contain local information. Option 4 needs no RGP setup.

## Reading the results

- Start with `test21-capture.csv` and `test21-summary.csv`. A crash, partial window or missing timing coverage leaves observations in the archive and excludes the drive from completed comparisons. Use Clean to assess performance. Compare Diagnostic program costs only with compatible timing coverage.
- `test21-draws.csv` separates generated programs selected for recorded commands, matched compute/reader pairs and completed timing spans. File counts describe preparation. They do not measure live use.
- `test21-resources.csv` covers first-use pipeline readiness, upload admission, lighting dispatches and recurring bindings. `test21-static.csv` ranks recurring pairs for investigation. Session observations can include loading and the menu. Logical output bytes are estimates, separate from resident VRAM.
- A matching binding can refer to changed content. Static geometry replay remains disabled until writes, streaming, LOD, instance data and resource lifetime can be checked. No game map is copied.
