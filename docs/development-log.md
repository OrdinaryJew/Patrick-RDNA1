# Patrick development log

[Start Patrick](../README.md) · [Release guide](release.md) · [Development through Test 62](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/dce63079b4d38286c305899e74c79bf3f7648420/legacy/docs/development-log.md) · [1.0.1 benchmarks](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1)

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
