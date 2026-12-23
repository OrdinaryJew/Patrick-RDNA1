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

## GPU diagnosis and reports

Once clean drives are complete, repeat the route with -ProfileGpu to locate expensive mesh pipelines. It changes timing overhead. Compare profiled runs only with one another.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Anchor -Scene Driving -ProfileGpu
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test3\Start.ps1 -Trial Batch -Scene Driving -ProfileGpu
~~~

- Upload the completed **Patrick 1.0.2 T3** ZIP from the Desktop after the report finishes. Include the trial, scene, OBS timing and any short video separately. Logs can include local paths and hardware information. The report excludes save data.
- Compare reads complete five-minute manual segments. It excludes profiles with GPU timing, binding traces, rejected or mismatched sizes, insufficient memory or native coverage, generated frames and nonzero present results. Check resolution.csv, status.txt and the per-segment summaries when a drive is missing.
- gpu-summary.csv weights whole intervals by frame count. MainMs includes measured graphics queue work and gaps once. AsyncMs is separate. MeshMs includes preparation, compute, compaction and raster. Pass39Ms and Pass22Ms are subsets of ComputeMs. mesh-pipelines.csv ranks up to 40 measured mesh labels. gpu-windows.csv preserves interval detail. Direct dispatch group counts omit indirect work.
- Batch can use a free slot in the existing ring when two requests collide. It retains ordering and full-capacity flushes. A partial compute root update requires matching signatures, auxiliary parameters and unique view slots. UAV outputs are rebound. The ordered index shader preserves finite checks and primitive order. Adaptive splitting uses the runtime's existing shader and resource layout checks. Review slot conflicts, remaps, skipped bindings and avoided split parts in native-summary.csv.

## Recovery and maintenance

If the automatic download fails, sign in to the [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51211137806), download the Patrick-102-T3 artifact and keep its original ZIP in Downloads. Alternatively pass -CandidateZip "D:\path\candidate.zip" on every invocation. The [build record](build.json) lists the expiration, archive and executable hashes. The runner checks the archive, all three patches, the executable and the test ledger before launch.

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
