# Patrick 1.0.2 · Test 17

Use the same launcher save, driver, route and camera as Test 16. Close Patrick, the game, OBS and AMD Developer Panel. Leave the working 1.0.1 installation and its save in place. Every drive uses a fresh copy of that save, one Patrick Unified profile and native 1920×1080. Test 16 stays installed separately.

## Start in Windows PowerShell

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test17.cmd
~~~

Check that the menu says **TEST 17 / 25a47b05a72c**. The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. For a custom path, use `.\dev\test17\Start.ps1 -GameExe 'FULL_PATH'` with `-Preload` to prepare, no additional switch for diagnostics or `-Clean` for performance.

**Choose 1 to check and reuse Test 17 caches.** On a fresh preparation Patrick fetches the [verified Windows candidate](build.json) and PresentMon, translates local shaders and prepares raster readers. If the mirror fails, sign in to GitHub, save the [original ZIP](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51761177145/artifacts/17838589184) in Downloads and follow the prompt. Leave the ZIP unopened. The [build run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51761177145) lists the exact artifact name. Patrick checks the archive, executable, AMD sampler and source patch hashes.

### Reuse and repair

Option 1 lists shader, layout and driver-cache counts under the current build in `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test17\Caches`. Keep the existing files. The active folder takes priority over a second, unfinished preparation. If the selector was lost, a completed folder can be reselected. Shaders and layouts stay in their own build. The launcher never scans the system-wide driver cache.

Option 1 also looks for Windows driver pipeline files in completed PatrickUnified caches from the pinned builds of Tests 10 through 17. It runs after a successful preparation or a cache hit. A source and destination must have the same unambiguous native hardware and driver fingerprint. Patrick checks each missing file's key format, header and length, then moves it on the same drive without overwriting anything. Pressing 1 again can resume an interrupted move. The runtime only loads exact pipeline keys and verifies their checksums and driver compatibility. An older test may recompile a moved pipeline if you reopen it. The reported MiB are data relocated. Existing duplicates, other profiles, captures and replay lists are left alone.

Patrick checks game file metadata, driver identity when available, shader requests, observed pairs and a list of prepared files. Extra runtime files are allowed. Older completed Test 17 caches lack a file-by-file inventory. The first check uses the saved summary, file counts, sizes and timestamps to establish one. This quick check cannot prove the contents of every entry. Expected unsupported shaders and skips remain visible. When the check finds no work it returns before staging a runtime, copying a save or invoking preparation.

Missing entries or changed inputs trigger native discovery in the same folder. The scanner reads game files again and reuses valid translations, layouts and driver fingerprints when compatible. Some driver checks can repeat. **11** requests that scan even when metadata is unchanged, with confirmation. Use it for suspected corruption or changes that preserved file size and time. It keeps the existing cache. Run **1** after deleting layouts.

Every drive shares the same local shader and pipeline directories. Startup prioritizes previously drawn graphics pipelines and route keys while keeping compute preparation eager. An unseen effect may still stall or appear late. For full graphics replay, exit the menu, set `$env:PATRICK_T17_FULL_REPLAY='1'` in Windows PowerShell and reopen the menu. Remove that variable to restore selective replay. Keep the same replay setting across comparison drives. The active profile records the selection.

The list starts with 4,125 observed mesh and pixel shader pairs. Diagnostic and AMD runs can collect another 4,067 identifiers locally for a later preload. Finish comparisons before preparing again so the inputs stay fixed. These are combinations to try. The number of matching pairs, generated variants, files, and active pipelines can all differ. Some shaders have no removable channels and some lack supported inputs. Keep the preload summary if the menu reports skips. If no reduced layouts are generated, run Diagnostic first and send that ZIP. If preparation reports a fatal error or never completes, save the console output. Do not erase other shader caches.

## Drive and compare

1. Run **2 – Diagnostic**. At the normal checkpoint press **Ctrl+Shift+1** once on the number row and repeat the same drive for 180 seconds. Wait for the manual capture to finish. The automatic opening segment runs for the first 480 seconds from the first present, including loading. The two can overlap. Leave the game running for both if possible.
2. Exit normally. Keep the consoles open until Patrick prints the Desktop ZIP path and returns to the menu. Run **3 – Clean** on the same route. This is the primary FPS result. The extra diagnostic GPU measurements and sensor polling change the workload.
3. Run **10 – Clean, Topology Off** if the normal drive used triangle reuse. This isolates the new index cache and keeps the compact layouts. Run **8 – Clean, Layouts Off** to disable both. No new preload is needed. For a close result, repeat **3** and **10** in reverse order to check for run-to-run variation.
4. Run **4 – AMD Profile** separately. The menu searches for the AMD tools, including the AMD-Developer-Tools folder in Documents. Drive past frame 4,750 and finish the manual segment. Check that the archive includes `Patrick T17 - AMD Profile.rgp`. A missing trace, mismatched trigger or incomplete segment cannot qualify for the AMD comparison. Review the trace before sharing it.

**Ctrl+Shift+0** cancels the current manual capture. Use **Ctrl+Shift** with **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Check fences, vehicle edges, thin objects, foliage and shadows while turning the camera. Report any new holes, flicker, stretched triangles or focus corruption. Record footage in a separate run.

Send the Desktop ZIPs marked **T17** and a short note on the route, driver and any visual changes. Send **Diagnostic** and **Clean** first if time is limited. Never upload the game, generated shader cache or save. The archive retains raw timing and log files. Review it for local paths before sharing.

## What the reports measure

| File | Interpretation |
|---|---|
| `test17-summary.csv`, `test17-peaks.csv`, `test17-deadlines.csv` | Manual mean, P99, worst intervals and deadlines. Inspect the review flags and missed mesh work before comparing. |
| `test17-compute-compilations.csv` | Static counts from targeted shader translations when observed. A cached program can have no new compilation. |
| `test17-assets.csv`, `test17-impact.csv` | Layout and reader preparation, accepted pipelines and direct traffic estimates. Cache file size does not measure resident VRAM. |
| `test17-topology.csv` | Eligible direct draws and sampled four-face blocks. Only Diagnostic and AMD Profile read GPU reuse flags. Empty and live matches are separated. |
| `test17-program-comparison.csv` | Manual GPU timings against the same Test 16 mode. Compute targets include the number of observed compilations. Positive deltas mean slower. Missing work stays blank and the Test 16 Diagnostic baseline is review-only. |
| `test17-memory.csv`, `report-timing.csv` | Memory pressure, elapsed time by reporting stage and the readers used for GPU and per-frame data. Both have a PowerShell fallback. ZIP compression and verification time appear in the console. |

The triangle cache generates indices at draw time. It reuses an exact match in the same GPU slot, preserving current visibility and finite-position checks. Shader preparation cannot bake a whole scene from shader signatures alone. See [implementation and limits](../../docs/development-log.md#test-17-implementation).

## Recovery and cleanup

**6** recovers surviving files after an interrupted run. A recovered ZIP is incomplete and carries no score. **7** exits. After testing, **9** removes only the active Test 17 generated assets. **5** lists Test 17 cache paths for confirmation before deletion. Run **1** after either deletion to restore a full comparison. Both controls leave the launcher save and Test 16 caches in place.
