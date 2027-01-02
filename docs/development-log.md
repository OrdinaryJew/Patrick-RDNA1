# Patrick development log

[Start Patrick](../README.md) · [Build and validation](release.md) · [Development through Test 62](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/dce63079b4d38286c305899e74c79bf3f7648420/legacy/docs/development-log.md) · [1.0.1 benchmarks](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1)

## Patrick 1.0.3 · Test 1 · January 2, 2027

[Run Test 1](../README.md) · [Runtime](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/53277637696) · [Navi v17.7](https://github.com/kazin1898/Larp-Navi/releases/tag/v17.7) · [Validation](release.md)

### What the 1.0.2 drive showed

The reference RX 5500 XT 8 GB ran RDNA1 Optimized with FSR Native AA, 1920 × 1072 aligned input, 1080p output and frame generation off. The diagnostic had OBS open. The 179.89-second checkpoint included 3,012 measured intervals and averaged **16.74 FPS**. The slowest 30 seconds averaged **15.23 FPS**. Mean frame time was **59.74 ms**, including **55.02 ms** of reported GPU busy time. Minimum local memory headroom in that segment was 643 MiB. Use a matched Clean drive without recording software for a performance comparison.

- The largest visible lighting changes occur on the approach to a daylight intersection near a bus and on a bridge. Detail scale held at 0.50 over those examples. No measured shadow window reported a skip. A moving boundary could come from contact shading, the indirect light grid, cascade transitions or streamed scenery. The counters cannot identify the responsible pass.
- The phone transition briefly darkened the world while the minimap stayed visible. The separate startup clip had about 2.37 seconds of black between Play and the artwork. The diagnostic launch had zero missing startup shaders and a 1 ms world pipeline hold. These captures came from different starts.
- Four logged pipeline waits of 655, 255, 886 and 1,411 ms occurred after the timed segment. Within the checkpoint the P99 gap between Present calls was 106.67 ms, versus 83.31 ms between display changes. The mean Present call took 38.04 ms. Time from Present to display averaged 45.15 ms with a P95 of 65.27 ms. These overlapping intervals cannot be summed to estimate input latency.

### Changes to test

- **Renderer.** Patrick now pins v17.7 source and graphics libraries together. It inherits upstream scheduling, FastMesh and SSD streaming changes. The [new patch](../engine/continuity.patch) adapts the Vodka No Mesh Test 21 lighting tile to the current probe layout. Adjacent pixels share depth and lighting reads across a 16 × 16 group. The 8 × 8 pass remains available if compilation fails or the depth view, dimensions or rendering mode do not qualify.
- **Driving light.** Probe interpolation uses a stable pixel footprint. Contact shading fades near both cutoffs and lighting history responds faster during movement. The [optimized profile](../engine/Profile.cs) uses medium lighting, a 1.25 ambient cap and a 0.55–0.65 dynamic detail range. It retains distant shadows and non-RT probes. More detail at the low end can cost GPU time. The narrower range also lowers peak detail at higher frame rates.
- **Pacing and transitions.** AMD mesh emulation requests a third swap-chain buffer to reduce stalls waiting for an available buffer. Check steering latency and memory headroom. AMD FSR clears temporal history on skipped frames or large field-of-view changes. A one-shot Patrick notice covers a sparse menu-to-world transition when detected. It yields to real progress or detailed frames and times out after four seconds. It adds no loading wait. It cannot detect black pixels or shorten the game's transition.
- **Reporting.** Drive reports separate display changes from Present intervals, distinguish optional quad mask fallbacks from driver failures, and record long pipeline waits by completion time. The continuity section records activation of the tiled path, the loading notice, FSR resets and the streaming cache when the runtime reports them. Missing evidence stays unknown.

### SharedCache on Navi

The original Test 62 experiment stopped short of verifying a complete stored draw. Test 1 keeps the private index verification path from Test 64 and adds [cross-drive matching](../launcher/SharedCache.ps1). Successful Diagnostic runs retain compact identifiers per profile and scale, with a maximum of 128 shortlisted plans per drive. Markers remain useful for view comparisons and are optional for counting repeats. Recovery and Clean drives cannot publish new matches.

Reprocessing the 1.0.2 sample offline found 1,937 complete observations, 270 verified returns and 140 distinct repeated plans. Of these, 117 were smaller with packed indices including the ID table. One copy of each would total 340,050 bytes versus 421,476 bytes originally. This measures possible encoding size only. There were **zero replaced draws and zero omitted groups**. A matching index order says nothing conclusive about positions, materials, visibility or safe replay. No old binary cache, asset data or unverified live substitution was imported.

### Automated checks

[The Windows native test job](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/53277637696/job/164992762500) passed 202 selected tests, including HLSL compilation, tile boundaries, FSR gaps and the bounded loading notice. Four mesh tests were ignored and two device-dependent ambient tests were excluded. An independent CPU comparison of the tile and fallback address calculations matched at all 10,106,880 pixel and grid combinations across the three supported resolutions and two probe grids. This checks sampling addresses only. The hardware comparison remains open.

### Hardware acceptance

Repeat the [checkpoint and marked views](../README.md#run-a-comparison) with the same camera and lighting. Check whether the road boundary recedes, whether focus and the phone recover cleanly, and whether the loading notice appears only in the gap. Compare warmed Clean runs at Native first and Quality separately. Check frame times, display intervals, worst 30 seconds, input response and local memory. A stable 30 FPS requires consistent 33.33 ms frames. A brief 30 FPS peak cannot establish that result.

## Patrick 1.0.2 · December 30, 2026

### Evidence from Test 64

The RX 5500 XT diagnostic completed normally. Its three-minute manual driving segment averaged **17.04 FPS**, with **16.57 FPS** in the slowest 30 seconds, **94.04 ms** P99 frame time and **692 MiB** minimum local memory headroom. All 15 successful FSR samples showed 1920 × 1072 input and 1920 × 1080 output. The report now recognizes this aligned Native input and preserves the dimensions. This was a diagnostic run before the release changes. It cannot establish a release performance improvement.

The cache was populated. Preload finished 60,619 entries and reported 59,292 writes. Play listed 60,619 entries with no missing stored shaders. The old graphics settings let rendering continue with **19,700** queued at world entry. The graphics wait budget was four milliseconds. A later recording still displayed a cached pipeline progress indicator around 00:40. Loading a cached object and compiling a new pipeline are distinct events.

The first shadow summary omitted 1,312 of 1,312 draws for the far 640 × 640 cascade. Keeping three cascades dropped the fourth. The first ambient build also took about 1.7 seconds. Both were independent of the cache receipt.

### Changes in 1.0.2

Patrick stores its runtime, settings, profile caches, saves and logs under `%LOCALAPPDATA%\1.0.2`. On first use, it moves a matching Navi cache if the new location is empty and rechecks the data there. It copies existing settings and saves without overwriting earlier progress.

- [Graphics profiles](../engine/Profile.cs) come from the exact upstream selector. RDNA1 retains its crowd, traffic and dynamic detail settings. Both stock choices start from the console defaults. Patrick removes the mesh and vertex shadow exclusions, restores moderate contact shading and removes the short pipeline wait budgets.
- [Lighting](../engine/lighting.patch) prepares the AMD fallback passes before the menu is released, corrects the resolve projection using validated depth and camera inputs, invalidates screen-cell history after a hard turn or cut and joins mirror reads to the existing ambient fence.
- [Readiness](../engine/readiness.patch) verifies cached objects through the driver, holds input through enumeration and a stable empty queue, waits again for the world batch and keeps the existing memory guard. Driver crash exclusions remain in force. Distinct counters record cache loads, new creations, host failures and disk writes.
- [Preload](../launcher/Prepare-Shaders.ps1) and [shared cache](../launcher/Shared.ps1) check receipts, native revision, graphics settings, adapter and driver identity, catalogues, manifest entries and file inventory. An unchanged valid cache skips the temporary launch. Failed or incomplete queue evidence cannot authorize play. A complete queue with unconfirmed disk persistence reports a warning and requires a later check.
- [Desktop launcher](../launcher/MainWindow.xaml) and [session worker](../launcher/Drive.ps1) share the same profile for preparation and play. A verified one-time save import keeps the previous version's data separate. Diagnostics are opt-in.

The [native checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52820688453) ran 196 selected tests successfully. Four mesh tests were ignored and two additional device-dependent ambient cases were excluded. [Windows launcher checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52821605780) cover configuration, worker execution, cache invalidation, warm bypass, failed preparation, save persistence, reporting and capture. Verify the packaged program on hardware before publication.

### Fix for a startup failure after shader preparation

Five RX 5500 XT attempts finished the queue with no missing shaders, pending writes or write failures. The first finished 83,331 jobs and the next four finished 83,333 each. All five exited with code 1. Each counted the same six optional quad masks as host failures. The shaders for those masks produce no position output, so Navi cannot synthesize a pixel stage for them. Test 64 had already drawn with the original pipelines in this case.

Patrick now records that specific outcome as `quad_fallbacks` and leaves the ordinary pipeline in use. It still checks each base pipeline independently. Other creation errors, driver faults and incomplete queues still prevent launch. The tests cover the recorded counts, fallback handling, cache reuse, failure cases and a simulated launch. These checks do not measure gameplay on the repaired build.

### Geometry milestone

The Test 64 diagnostic verified 210 index plans and nine returns. It contained no road, guardrail or reference markers. There were no confirmed target matches or replaced draws. The release keeps the diagnostic path optional. For future collection, enable **Include geometry diagnostics** under benchmark recording. Mark road, guardrail and a view away from both with **Ctrl+Shift+7**, **8** and **9** respectively. Hold still for five seconds on each side of a marker. A matching index sequence alone cannot establish object identity or safe work removal.

## Earlier builds

The original setup instructions, test menus, probe design and measurements remain available in the [Test 64 snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/dce63079b4d38286c305899e74c79bf3f7648420/docs/development-log.md) and [Test 63 snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/29c117df4b2d65d7613ca186772b458c7974115e).
