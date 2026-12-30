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

**Choose 1 on the first run of this native build.** Keep your previous Patrick caches in place. The launcher checks the cache, moves compatible files automatically and prepares shaders and layouts for this build. Let it finish and return to the menu before starting a drive.

The menu shows **TEST 17** and the first 12 characters of the commit in [build.json](build.json). Patrick checks the downloaded runtime against that build. If the download mirror fails, use the launcher's GitHub link, sign in and save the exact ZIP it requests in Downloads. Leave the ZIP unopened.

The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. For a custom path, use `.\dev\test17\Start.ps1 -GameExe 'FULL_PATH' -Preload`. Remove `-Preload` for a diagnostic drive or replace it with `-Clean` for a performance check.

### Reuse and repair

All drives share the selected cache under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test17\Caches`. Choose **1** again if preparation was interrupted or you suspect missing or damaged files. Patrick reuses valid entries and checks replacements before automatic cleanup of old cache files. An earlier test may have to rebuild a moved pipeline if you run it again. Leave the Windows and AMD driver caches alone.

The first scan after updating can take as long as a fresh preload because the shader translation keys changed. Keep enough free disk space for the new set until it passes verification. The launcher carries over recorded pair IDs and compatible pipeline files from the previous Test 17 build. It checks the driver fingerprint before migration. It retires the old build's generated shader and layout records only when the new preload covers at least as many base shaders and matched pairs. Older Patrick Unified tests contribute compatible pipeline files. Unrelated files, unmatched driver caches and game saves stay in place.

During option 1 the native checker reads shader, layout, warm fingerprint and driver pipeline payloads. Missing or corrupt translations and layouts trigger preparation from the original game files. Driver pipeline objects need their game creation descriptions and are rebuilt during replay or on first use. A normal drive checks the prepared file inventory before starting, then validates native entries on demand. Check the latest migration totals under `Cache` in `active-profile.txt` and the listed, selected and queued counts in `shader-summary.csv`.

Every launch replays the full known pipeline list, including entries the previous drive never drew. The runtime validates cached data and limits how much stays in memory. The first launch can take longer, especially after a driver change. Even a cache hit may need driver work. A scene can also request a combination that was never seen during preparation.

**Preload finished with skips** can appear when the runtime cannot translate a variant or the GPU lacks support for a particular pipeline. The asset count includes layouts and raster readers. It is separate from the game's pipeline progress counter. If preparation fails, keep the console output. If it completes with skips, run **2** and keep the Diagnostic ZIP. Finish comparison drives before preparing again so that new observations do not change the test inputs.

## Drive and compare

1. Run **2 – Diagnostic**. At the normal checkpoint press **Ctrl+Shift+1** once on the number row and repeat the same drive for 180 seconds. Wait for the manual capture to finish. The automatic opening segment runs for the first 480 seconds from the first present, including loading. The two can overlap. Leave the game running for both if possible.
2. Exit normally. Keep the consoles open until Patrick prints the Desktop ZIP path and returns to the menu. Run **3 – Clean** on the same route. This is the primary FPS result. The extra diagnostic GPU measurements and sensor polling change the workload.
3. Run **7 – Clean, Topology Off** if the normal drive used triangle reuse. This isolates the new index cache and keeps the compact layouts. Run **6 – Clean, Layouts Off** to disable both. No new preload is needed. For a close result, repeat **3** and **7** in reverse order to check for run-to-run variation.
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

## Recovery and exit

Choose **5** to recover surviving files after an interrupted drive. Recovered ZIPs are marked incomplete and carry no score. Choose **8** to exit.
