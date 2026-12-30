# Patrick 1.0.2 · Test 22

[Test 21 results](../../docs/development-log.md#test-21-driving-results) · [Runtime changes](../../docs/development-log.md#test-22-implementation) · [Build identity](build.json) · [Native patch](runtime.patch)

Use the installed Patrick 1.0.1 launcher save, the same driver and the same route and direction as Test 21. Leave the game at native 1920×1080. Keep OBS and Radeon Developer Panel closed. The baseline uses generated layouts, full pipeline replay, no triangle reuse and no frame generation. We are checking for better frame pacing and more VRAM headroom without losing road, shadow, lighting or focus quality.

## Update and prepare

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and any local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test22.cmd
```

Keep Test 21 in place. **Back up any results you only have in the old local Test 21 folder.** After successful migration the preparer can remove the entire owned `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test21` folder, including packages and completed local run copies. The launcher save and Desktop ZIPs live outside that folder. Unknown folders, redirected paths and unfinished recordings can defer cleanup.

Choose **1 once** and let it return to the menu. Accept the verified package download if prompted. Keep the preparation output. The launcher checks the previous inventory, game and driver identity. An unchanged verified cache can move as a directory. If the only change is 1–64 newly observed shader pairs, Patrick tries to generate those from the local shader replay. A missing input, larger change or invalid result can trigger normal repair during the same operation. The quick check uses recorded names, sizes and timestamps. An edit preserving size and timestamp can evade it. Driver validation still occurs at replay.

A completed preparation can show skips for unsupported variants. If the menu still says preload required, keep both caches in place and save the exact error. Repeating option 1 on an unchanged ready cache should skip compilation and staging.

## Three drives in order

| Option | What it records | What to watch |
|---|---|---|
| **2 · Diagnostic** | GPU timings, sensors and recurring mesh inputs | Roads, foliage, shadow edges, light transitions, focus and missing objects |
| **3 · Clean** | Primary timing run with detailed GPU profiling off | Frame pacing, long stalls and VRAM headroom |
| **4 · AMD Profile** | Five minutes of hardware telemetry and frame data, with no raw trace | Let the window finish even after the manual recording ends |

For each drive, let pipeline replay finish and enter the same game save. At the usual checkpoint press **Ctrl+Shift+1** once. Drive for three minutes along the same route. **Ctrl+Shift+0** cancels a mistake. The first eight minutes are captured automatically, including loading. In option 4 the five-minute window starts on sustained geometry activity. Start the manual drive promptly so it fits, ideally within the first two minutes of the window. Two high tones end the manual segment. Keep driving on option 4 until the AMD countdown ends and three low tones sound. The extra three seconds let late samples arrive. Wait for the eight-minute automatic recording as well. Exit the game normally and leave PowerShell open until the Desktop ZIP appears. Send the three ZIPs and mention any detour, stall or visual change. Use **5** to recover an interrupted recording.

An extra **3** on the same route is the most useful repeat. Option **6** disables both generated layouts and triangle reuse, **7** turns triangle reuse on with generated layouts, and **8** exits. **Skip 9 for routine testing.** It requests an optional Radeon GPU Profiler snapshot at frame 6400 with hardware breadcrumbs and can hang the GPU. The trace can contain local information. Option 4 needs no RGP setup.

To mark a problem, press **Ctrl+Shift** with **2** for focus, **3** for lighting, **4** for shadow, **5** for geometry or **6** for a stutter. Keep the route consistent. Mention traffic or any detour with the results.

## Reading the results

| Report | What to check |
|---|---|
| `test22-capture.csv` and `test22-summary.csv` | Manual duration, coverage, eligibility, average frame time and long frames. A partial AMD recording can still have a complete manual segment. Tail values give the milliseconds from the last sample to the requested end. |
| `test22-workload.csv` and `test22-workload-pairs.csv` | Eligible Clean runs only. Check matched coverage before comparing the frame-weighted averages. A match cannot establish identical scenery or traffic. |
| `test22-program-comparison.csv` and `test22-pressure.csv` | Eligible Diagnostic program costs and the difference between the eight fastest and eight slowest GPU windows. Main is the total. Individual programs are part of Compute. |
| `test22-draws.csv` and `test22-resources.csv` | Recorded use of generated assets, completed timing spans, index bindings avoided, compute binding limits, first-use misses and unresolved mesh inputs. Capacity changes are cumulative allocation requests, separate from resident VRAM. |
| `test22-static.csv` | Measured GPU stages by shader pair and recurring input observations. Check whether both stages were measured. The survey includes session activity beyond the drive. Recurring inputs alone cannot authorize static geometry replay. |
| `active-profile.txt` | Cache method, number of new pairs, fallback, preparation time, verified entry counts and cleanup status. |

The [Clean reference](clean-reference.csv) contains only aggregate workload and frame statistics for eighteen ten-second windows. Each Test 21 window can match once. The comparison chooses the closest available workload within 5% for mesh items and batches and 7.5% for indexed draws. Selection uses no frame times. The [Diagnostic reference](reference.csv) keeps per-program data separate from Clean.
