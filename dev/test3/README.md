# Patrick 1.0.2 · Test 3

Start with **Anchor** and **Batch**. The other four runs diagnose lighting, shadows and focus. All six request **1920×1080 output** with FSR. Test 2 rendered internally at 1280×720 at this output. The reports check both sizes. Frame generation stays off. Full shadow meshes, indexed mesh emulation, the Test 2 Throughput optimizations, texture detail, residency policy, upload limits and RAM safeguards stay enabled.

Each run copies the installed Patrick 1.0.1 save and settings. Progress stays in the private copy. Start each comparison from the same launcher save. You can keep Test 1 and 2 caches. Test 3 uses a separate cache per candidate and trial.

## Update once

Run [Patrick 1.0.1](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1) once, check the desired save and close Patrick and the game. Use ordinary Windows PowerShell with Git installed.

~~~powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if (!(Test-Path "$repo\.git")) {
    git clone --single-branch --branch prerelease-1.0.2 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
    if ($LASTEXITCODE) { throw 'Check the clone error before proceeding.' }
}
Set-Location -LiteralPath $repo
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Check the branch before updating.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the update error before proceeding.' }
~~~

The runner looks for GTA VI Game Files\game_scarlett_master.exe on the Desktop. Add -GameExe "D:\path\game_scarlett_master.exe" to each command for a different location. It downloads the tested runtime automatically. No local compilation or release reinstall is required on a working 1.0.1 setup.

## Two five-minute drives

Prepare each performance trial once before its first measured run. Run the commands in order, one at a time.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Driving -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Driving
~~~

Wait for the world to settle. Start from a repeatable point with the same vehicle, route, camera and similar weather. Keep OBS closed during timed drives. Press **Ctrl+Shift+1**, drive for five minutes and wait for the double tone. Exit normally and wait for the finished Desktop ZIP. Repeat with Batch.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Batch -Scene Driving -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Batch -Scene Driving
~~~

The first eight minutes from the first present are still automatic. This may include loading or free roam from the copied save. The manual capture can overlap that interval. **Ctrl+Shift+0** cancels only the active manual segment. To test a mission, use -Scene Mission for both runs. Scene names label your captures. They do not move the player.

Compare clean drives in the same PowerShell window with the following command. Keep the uncompressed report folders alongside the ZIPs.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Compare.ps1 -Scene Driving
~~~

Repeat in reverse order before adopting a change. Check average, worst 30 seconds, slowest 1% FPS, P95/P99 frame times, slow frames, missing geometry, peak RAM, peak local usage and minimum budget margin. Slowest 1% FPS uses 1000 divided by the mean duration in milliseconds of the slowest 1% of intervals, rounded up to a whole frame count. Investigate rising dropped draws even if average FPS increases. Test 2 Throughput had 864 MiB minimum headroom and a 12.96 GiB peak working set on its clean drive. These are comparison points for the same machine and route.

## Focus comparison

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Inspect -Scene Aim
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Surface -Scene Aim
~~~

Use one command at a time. Let compilation settle. Short visual runs can skip preload. Record a short video for each. Aim normally as Jason for eight seconds, activate focus and press **Ctrl+Shift+2** immediately, even if the image looks correct. Hold for five seconds. Turn focus off for ten seconds and repeat from the pickup. Wait five more seconds after the last marker before exiting. No five-minute segment is required for visual checks.

Inspect uses the Anchor renderer with diagnostic tracing. Surface adds isolation of shared, single-sample 1920×1080 RGBA8 and RG8 targets in placed and tiled pools. It admits up to 96 MiB of eligible texture sizes per process. This limits admissions, while total VRAM also depends on alignment, allocation and other resources. Compare surface_targets_total, surface_bytes_total and surface_denied_total in probe-totals.csv. Zero targets means the test did not exercise the fix.

The trace buffers ten seconds and saves about seven seconds before through four seconds after a marker, sampled by stage, shader and viewport in 250 ms buckets. It records up to 12 table references and appends known backing dimensions. It does not read pixel data. Capacity is 1,024 signatures per bucket, 42,000 buffered rows and 300,000 written rows. Check status.txt for overflow or weak coverage. marker-bindings.csv compares 6–3.5 seconds before each press with 1.5 seconds before through 1 second after. A signature near a marker is a lead for investigation.

## Lighting and shadows

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Camera
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Steady -Scene Camera
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Cascade -Scene Camera
~~~

Film the same slow pan from the bedroom curtains past the fan to the orange wall. Hold for five seconds, reverse and repeat twice. Walk outside and turn around a vehicle, trees and building edges. Press **Ctrl+Shift+3** for lighting jumps and **Ctrl+Shift+4** for shadow errors. Include the approximate video time and whether the artifact improved, persisted or returned.

Steady can recover camera samples from the same frame only. For missing camera data it stabilizes global ambient brightness in both directions and releases history on discontinuities. Check for dark walls, lingering brightness and visible jumps. Cascade applies the Atlas depth-only viewport and scissor treatment on top of Throughput. Compare depth_boundaries with depth_flushes to see whether the boundaries actually emitted pending work.

## What to capture before the renderer redesign

An existing clean Test 3 Anchor drive is still useful. Run the clean Batch drive next with the commands above. The clean executable and rendering settings are unchanged. New reports sample whether OBS is open once per second with the RAM readings. This records presence only. An open OBS process during the manual segment excludes that segment from the clean comparison. Opening OBS afterward is fine. Older reports are marked Legacy because they lack that check.

| Shortcut | Action |
| --- | --- |
| Ctrl+Shift+1 | Begin a five-minute segment |
| Ctrl+Shift+0 | Cancel the current manual segment |
| Ctrl+Shift+2 / 3 / 4 | Mark focus, lighting or shadow defects |
| Ctrl+Shift+5 | Mark missing, stretched, flickering or wrongly ordered geometry |
| Ctrl+Shift+6 | Mark a hitch or visible pause |

If another application owns 5 or 6 the recorder warns and keeps shortcuts 0 through 4. Use the top number row. Mark as soon as the issue is visible. The automatic eight-minute capture still starts from the first game present.

After the timed drive, repeat any visible defect from the same save and camera angle with OBS. Include a few seconds of normal rendering before and after the issue and note the vehicle, location and approximate video time. Send the clip separately. For a mission recording choose -Scene Mission and press the marker keys as needed. The recorder keeps events after eight minutes until game exit. Visual evidence is needed to evaluate mesh accuracy. The probes cannot determine which pixels or triangles should have been visible.

## GPU diagnosis and reports

After the clean and visual comparisons, profile Anchor and Batch on the same drive with OBS closed. The -ProfileGpu switch selects a [separate native build](profile.json) with its own cache. Do the corresponding preload once for each profile. Use Ctrl+Shift+1 at the usual checkpoint for each drive.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Driving -ProfileGpu -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Driving -ProfileGpu
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Batch -Scene Driving -ProfileGpu -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Batch -Scene Driving -ProfileGpu
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Compare.ps1 -Scene Driving -ProfileGpu
~~~

Timing instrumentation adds CPU work and GPU timestamp queries. Use these drives to locate costs. Compare only matching build, scene and timing mode. If gpu-summary.csv reports lost marks, repeat **both** GPU runs with -ProfileGpu -CoarseGpu to turn off per-mesh-pipeline labels. Coarse mode keeps the batch counters and broad phase timings. If losses persist, leave attribution unresolved.

### Reading the reports

- **workload-summary.csv** separates collisions on a full ring, a configured batch limit and a ring with spare slots. SpareRemapPct measures successful remaps among spare-slot collisions. Check occupancy, flushes, stage changes and actual time saved. Indirect group caps and output reservations are upper bounds. They cannot establish GPU bandwidth, actual triangle counts or VRAM usage.
- **workload-windows.csv** aligns ten-second PresentMon windows with native counts, mesh activity and memory pressure. **cpu-phases.csv** shows CPU recording costs per present over matched samples. Phases can overlap. Never add these to GPU milliseconds.
- **event-windows.csv** retains run-wide counter changes within two seconds of every marker. **marker-workload.csv** separates before and after for events in a scored interval. **marker-pipelines.csv** lists costly mesh and compute work in neighboring GPU intervals when available. The intervals are wider than a frame and identify candidates for investigation.
- **gpu-summary.csv** reports frame-weighted time in complete GPU intervals. MainMs counts graphics work and gaps once. AsyncMs is separate. Pass39Ms and Pass22Ms are included in ComputeMs. **mesh-pipelines.csv** and **compute-pipelines.csv** rank costs across all covered frames. **gpu-windows.csv** retains individual intervals. Review low coverage, missed marks and timestamp allocation failures before drawing conclusions.
- **native-summary.csv**, **probe-totals.csv** and raw CSVs retain failures, skipped work, resource bindings and group counts. A nonindexed fallback or absent optional guard is a lead, not proof of a rendering error. Duplicate slots, failed submissions or an unexpected change in dropped work deserve an immediate visual check.
- Keep the Desktop report folders for Compare. Send the finished ZIP after PowerShell exits. The report excludes the save but may contain local paths and hardware information. The standard comparison filters wrong sizes, partial runs, generated frames, traces, instrumented runs, incomplete sampling and detected recorder interference.

## Recovery and maintenance

For clean runs use the [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51211137806). For -ProfileGpu use the [diagnostic build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51229739045). If automatic retrieval fails, download the matching original artifact ZIP into Downloads and keep its filename. Alternatively pass -CandidateZip "D:\path\candidate.zip" on every invocation. The [clean record](build.json) or [profile record](profile.json) lists the expiration, archive and executable hashes. The runner checks the archive, the applicable patch chain, the executable and the test ledger before launch.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Clear-Caches.ps1
~~~

Preview first. Add -Delete to confirm individual Test 3 cache removals. Decline Packages if you want to keep the downloaded candidate. This leaves previous generations, system caches, save copies and the release alone. Runs and private data remain under %LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test3\Runs.

## Upstream review

The [development log](../../docs/development-log.md#test-2-findings-and-test-3-design) records Test 2 hardware results. These are the main source leads for this build.

- [Frostbite](https://github.com/Cr1TiKa7/frostbite/commit/05ec75398c54d78f0f3f5f1541afc8056b5af1bc) identified the output-sized color formats. Patrick adds a separate trial, admission limit and counters. [BetterAura](https://github.com/GaelSchenone/BetterAura/commit/c115a1b8a70736aa9581aec77b453889ef94424f) and [devil](https://github.com/heicfast/devil/commit/8383c4c2db4ec1c5349841e10f6673150a442211) informed the review of retained contents. Broad discard clears risk erasing valid data.
- [Bittersweet slot reuse](https://github.com/Dany0443/bittersweet/commit/1f3dab24e6529f0ae72cc082163bf00e009dc6c8) and [RDNA1 observations](https://github.com/Dany0443/bittersweet/commit/b55cb290653bce417ba011dbdd104b38312b8719) informed Batch. [Larp-Navi](https://github.com/kazin1898/Larp-Navi/commit/d7087b767c3a6c9b78497c88144a5b306f3c405d) uses different slot sizes. Patrick keeps the measured allocation and collects per-pipeline evidence before resizing.
- [reMono](https://github.com/Vednix/reMono/commit/cc3f0a3327164cec18c424c657865fc7798c3357) informed the indoor lighting review. Patrick handles absent camera samples explicitly. [420port](https://github.com/Pokekids/420port/commit/8455a73e463c3ddbcf6fbf7c766ffe66854661c6) explored indexed watch lookups. The pinned source already narrows searches by bucket.
- The original runtime host became unavailable. Test 3 fetches the [same pinned revision](https://github.com/LuckyVand/Vodka_AMD_Low_End_PC/commit/7fc1ea06e380a0159d895c24743615d24f23bcdc) through another public fork. The [Patrick recipe](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/5806dd798f8cc609c9e94d33e8e1f4915ab72b12) verifies the original Git tree and the [Legacy overlay](https://github.com/cgz12345/vodka-legacy/commit/5df866d324069c4991508f8d14d1492eebae852e) file ledger before applying the release, Test 1, Test 2 and Test 3 patch chain.

## Prepare all Test 3 profiles

From the updated prerelease checkout with the game closed, run the following command once to queue every profile in this generation. It shows scan progress, elapsed time and a summary per profile. Existing caches are retained. For the separate Test 3 diagnostic build, append -ProfileGpu. Older builds require their pinned ZIP or a cached copy.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -PreloadAll
~~~
