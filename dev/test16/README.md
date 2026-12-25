# Patrick 1.0.2 · Test 16

Use **Patrick Unified at native 1920×1080**. This build tests whether smaller mesh outputs, fewer GPU preparation commands and shared lighting work improve driving. It retains the focus workaround and starts each run from an isolated copy of the Patrick 1.0.1 save. Keep the same checkpoint and visual settings. [Test 15 results](../../docs/development-log.md#test-15-results) · [Implementation and limits](../../docs/development-log.md#test-16-implementation)

**Check that the menu shows `bb0857654f53`. Run option 1 once for this build, even after preparing `09979d005d7f`.** It scans local game shader data, prepares shaders and builds compatible mesh layouts under `PatrickLayouts16` inside the selected Test 16 cache. The game files stay in place. No old shader cache, separate asset pack, BIOS changes or manual cache deletion are required. A clean launch uses the prepared generation with a fresh in-process cache. Leave the old cache intact until the comparison is complete. Keep the same prepared generation throughout the drives.

## Start on Windows

Close Patrick and the game. Keep your working 1.0.1 installation and save in place. Close OBS and the AMD Developer Panel. Keep the same graphics driver, route and camera for all three runs.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check your branch and local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test16.cmd
~~~

The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. If yours differs, use `dev\test16\Start.ps1` with `-GameExe` and the full path. Add `-Preload` for shader preparation, omit it for diagnostics, or use `-Clean` for the performance run.

Option 1 checks the package cache and Downloads, then tries the GitHub CLI when available and a short mirror request. It verifies the [pinned archive](build.json), executable, AMD sampler and source patches. No extra CLI installation is required.

### If the mirror times out or returns HTTP 504

1. Sign in to GitHub in your browser and [download the Test 16 ZIP](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51743714149/artifacts/17832995045). On the [build page](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51743714149), the artifact is named `Patrick-102-T16-bb0857654f5339ad260b77683a347a704e745909`.
2. Leave the ZIP unopened in Downloads. Browser duplicates such as ` (1).zip` are supported. If option 1 has opened the browser, wait for the download to finish and press Enter in Patrick. You can also paste the full ZIP path at that prompt. If you already returned to the menu, choose 1 again.
3. Wait for the local shader scan to finish. Patrick keeps a verified copy of the ZIP for subsequent launches. A 504 during the runtime download occurs before shader compilation and does not require clearing existing caches.

## Run in order

| Menu | Action | What to do |
|---|---|---|
| **1** | Prepare shaders and layouts | Run once. Wait for the menu to return. The scan can finish with skips. Keep the record and continue when the menu allows a drive. |
| **2** | Diagnostic | Drive the usual route. Record a manual sample and mark any geometry, lighting or pacing issues. GPU timings, Windows counters and available AMD sensors run automatically. |
| **3** | Clean | Repeat the route without extra GPU timing or AMD polling. This is the performance check. |
| **4** | AMD Profile | Repeat the drive and keep driving through frame 4,750. The AMD CLI requests one GPU trace automatically. |
| **5** | Delete shaders and layouts | After testing, review the paths and confirm only if you want to remove Test 16 shader generations including their generated layouts. The list of observed pair IDs, saves, result ZIPs and downloaded packages stay in place. |
| **6** | Recover | After closing the game and recorders, collect the newest unreported Test 16 session with surviving telemetry. The ZIP is labeled `RECOVERED INCOMPLETE`. |
| **7** | Exit | Close the menu after the ZIP is ready. |
| **8** | Optional Clean comparison | If option 3 reports compact pipelines or pruned writes, repeat the route with generated assets disabled. With only standard or indexed shaders accepted, this mainly checks startup costs. This leaves the cache intact. |
| **9** | Delete generated assets only | Remove the active build’s generated layouts and unpack shaders after confirmation. Option 1 regenerates them. |

The first **480 seconds** from the first game present record automatically and include loading. At the usual checkpoint press **Ctrl+Shift+1** once using the number row. Drive for **180 seconds**. **Ctrl+Shift+0** cancels only the active manual segment. Wait for both recordings and the AMD trace if requested. Exit through the game. Keep both PowerShell windows open until packaging finishes.

Use **Ctrl+Shift** with **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Check moving cars, fences and foliage for missing triangles. Check lighting while turning and crossing bright and shaded surfaces. Press a marker as soon as you see an issue.

## What to return

Send the three Desktop ZIPs labeled **Diagnostic**, **Clean** and **AMD Profile**, plus a short note about the route and anything unusual. Include the **Layouts Off** ZIP if you ran option 8. If time is limited prioritize Diagnostic and Clean. Keep layout files on your PC. Review the contents before sharing. The AMD ZIP can include application data in `Patrick T16 - AMD Profile.rgp`. The profiler searches `Documents\AMD-Developer-Tools`, redirected Documents, the AMD suite under Program Files and PATH for `RadeonDeveloperPanelCLI.exe`. Use a trusted AMD installation. A missing trace is flagged in `status.txt`. Local trace logs are under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test16\Runs\<run>\Capture`.

Recovery cannot reconstruct missing rows or recreate a clean benchmark. It skips completed reports, existing ZIPs and previous recoveries. It does not read saves or shader caches.

## Check the preload before driving

The first Test 16 scan found 58 candidate variants and made no files. The [revised generator](assets.patch) joins **882 observed mesh and pixel pairs** with shaders found on your PC. A pair can have multiple translations. The menu counts files including unpack shaders. Use the summary to interpret the result.

| Preload message | What it measures |
|---|---|
| `pairs` / `matched` | Requested combinations and combinations for which both stages were found. A match is only a candidate. |
| Smaller records | Layouts that reduce the bytes requested for each mesh group. |
| Fewer writes | Layouts that skip writes to unused components without shrinking the record. |
| Standard / indexed shaders | Prepared vertex shaders for reading the records. These can reduce work during pipeline setup, even for a full-size record. |
| `input_limit` / `report_failed` | Inputs excluded by size limits and whether the preload could write the audit. |

If both layout counts are zero, **keep the cache**. Run option 2 once. Share its ZIP and the lines starting with `Patrick assets16` before doing comparison drives. For a failed launch, use option 6 if needed. The audit next to `patrick-preload.txt` is named `patrick-assets16.csv`. It records which input was unavailable, linkage and translation failures, size limits and file errors.

Diagnostic and AMD drives record runtime decisions in `native.assets.csv`. New exact mesh and pixel ID pairs are saved for a future option 1, up to 4,096 total pairs. The comparison uses a fixed list throughout the current generation. Neither the audits nor the ID list contain the compiled shader programs. Keep local cache files on your machine.

## Did the new paths run?

- **Local assets.** Compare preload counts with runtime pipeline acceptance in `test16-assets.csv`. Check `test16-decisions.csv` for rejection reasons and distinct pairs per reason. Some pairs occur in several categories. `LayoutReductionPct` compares summed group strides of accepted color pipelines before and after packing. A smaller stride alone does not establish a frame-time improvement.
- **Where to optimize.** Open `asset-pair-costs.csv` in a profiled manual folder. Start with high mean time and an OK timing status. Each row covers one shader pair and stage. The session may have accepted one pipeline and rejected another for the same pair. Check all the decision codes. Mesh-only rows have no pixel pairing.
- **Manual drive.** In `test16-impact.csv`, compare compact and pruned requests from complete windows. Estimated direct bytes avoided use the original and selected sizes times the requested groups. An indirect maximum is not an actual group count. These estimates cannot measure memory bus traffic or VRAM savings.
- **Test 17 evidence.** Profiled manual folders include `geometry-survey.csv` when there are usable counter windows. Compare repeat intervals, changes in bindings, unresolved inputs and overlapping writes. Repeated locations cannot prove static geometry. `compute-shapes.csv` separates selected programs by queue, direct dimensions or indirect limit when GPU timestamps are available. Check timing coverage before ranking them.
- **Mesh and memory.** `test16-impact.csv` uses complete manual windows. Check record counts, grouped dispatches, avoided barrier calls and fallback batches. When the counters agree, records equal dispatches plus dispatches saved. Compare combined growth refusals with Test 15, since some refusals now happen earlier.
- **Frame pacing.** `test16-deadlines.csv` counts misses and longest streaks for 60 ms, 50 ms, 30 FPS, 40 FPS and 60 FPS. Its timing verdict requires a qualified Clean run. Review the raw display intervals and visual markers separately. **60 ms is 16.67 FPS. 60 FPS requires 16.67 ms.**
- **Shader costs.** The manual folder's `route-costs.csv` matches 29 mesh and pixel pairs in two stages and six compute programs with the [Test 15 AMD reference](route-costs.csv). The difference is current minus reference in milliseconds. A negative number means less measured time. Check spans per frame and scene content. Missing programs, Diagnostic runs, incomplete segments and failed timing checks leave the difference blank. These timings describe the entire program including draws that used the original path.
- **Streaming.** When present, `streaming-bursts.csv` in the manual folder lists aligned intervals with at least 5 ms of mip submission work, largest first. Check `MipBursts5ms` against `MipMeasured` in each row of `frame-bands.csv`. This time can overlap other work. Missing rows can mean missing coverage.
- **Visual checks.** Watch the same buildings and passing vehicles as you turn, then check glass, foliage, distant shadows, faces, lights and the focus effect. For a separate quality check repeat a suspect camera movement with option 8. Report the marker time and whether the issue changed. Never include a deliberately altered route in the driving comparison.

## Reading the measurements

Start with `test16-memory.csv` for each manual segment. Use `memory-windows.csv` inside the segment for complete ten-second frame windows with advancing native counters. `memory-peaks.csv` ranks up to three windows by worst submission interval. Blanks mean unavailable data, disabled diagnostics or a zero denominator. See `bottleneck-windows.csv` for raw deltas, coverage and partial windows.

- **Hybrid memory** — Compare the fraction of samples with less than 1 GiB of margin and the fraction with the extension active. Check mean live and reserved shared heap space, larger placements and peer upload reuse. Growth or heap creation denials are tracked for the adaptive path. Resource creation and retention failures cover shared placements. Admission denials include ineligible classes, caps and memory pressure. These events have different scopes. Use `probe-totals.csv` for the whole session, including work before the manual drive.
- **Slow frames** — In `frame-bands.csv`, compare affected intervals divided by observed intervals across bands. A blank percentage means no eligible pair of samples. Use `pacing.csv` to inspect individual events, including pending and terminal pipeline misses, missed groups, pool trims and allocation failures. Check `memory-windows.csv` for ten-second GPU, CPU and RAM context. MeshCSms is the compute portion only.
- **RAM** — Compare shader hits, admissions, releases, budget samples and time spent in successful file reads. The cache stores validated file bytes and still decodes each hit. Hit bytes do not imply the same amount of physical disk traffic saved.
- **Mesh** — Compare direct prior-frame binding repeats and indirect argument-location repeats separately. Neither proves that the underlying geometry can be reused. Check conflicts, survey CPU time and actual mesh GPU time.
- **Compute** — Padding is the fraction of launched threads beyond the requested dimensions for eligible direct thread-count calls. Shader execution time and AMD trace data determine whether this is worth changing.
- **Streaming** — Check upload footprints, copy lists, tile dependencies, declared readback ranges, barriers, preparation and wait times. Compare against available memory, commit and logical CPU usage in `hardware.csv` on profiled runs. Hardware counters can be unavailable. Preserve the original ZIP for investigation.


- Compare **Clean** against Test 15 and the faster Test 14. The diagnostic and AMD runs help explain a slowdown. They include additional instrumentation.
- Each manual segment includes `pacing.csv` with submission and display intervals, previous Present call duration, AMD trigger proximity and matched preparation costs. The peak report withholds display P99 and maximum when samples are incomplete. Proximity to a trace is a warning, not proof of a profiling stall.
- The legacy `mesh_pair128_*` wire counters now describe the four-triangle kernel. Check `QuadPct` for use and `QuadNarrowPct` for its 16-bit share. Compare time and visual quality alongside coverage. Check `flags_undeclared`, `flags_unbound` and `flags_view_rejected` before changing Final Gather. Mip burst time is part of upload work. Avoid double counting it.

- `test16-summary.csv` reports the scene, mode, measured FPS, mean, P99, peak and minimum budget margin. Only a complete clean manual drive with correct resolution and passing capture checks qualifies. The peak must be strictly below 100 ms. The stretch target is below 80 ms. The 60 ms mean and 1,024 MiB budget margin remain independent goals.
- `test16-peaks.csv` independently reconstructs raw intervals on the primary process and swap chain. It withholds verdicts for ambiguous, gapped or incomplete captures. Each manual folder includes `peak-frames.csv` for intervals at least 80 ms plus the worst frame, and `frame-bands.csv` for the median timing and sample count in each of three ranges. A blank means no reliable measurement.
- Native attribution uses Present completion time within 3 ms, consecutive successful native presents and an unchanged timing window. Preparation counters are cumulative worker time. Settling can overlap those phases. Do not add CPU, GPU and Present durations.
- `test16-paths.csv` and `test16-budget.csv` show four-triangle mesh coverage, index format, indirect compute handling, gather validation, lighting pipeline creation and preparation costs. Quad coverage is measured over ordered, nonfused candidate draws. A successful pipeline creation alone cannot establish a speedup.
- `mesh-sensitivity.csv` and `compute-sensitivity.csv` report frame-weighted GPU time, measured spans and correlation with other work on the same queue. A span can contain multiple commands. Treat partial timestamp coverage as provisional.
- `amd-cache-windows.csv` ranks peak requests and peak misses separately for supported RDF3 traces in groups of 256 samples. Partial tails remain visible but unranked. The trace covers a single capture and does not identify the shader responsible for each cache miss.

[Development log](../../docs/development-log.md#test-16-redesign-decisions) · [Runtime changes](runtime.patch)
