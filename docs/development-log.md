# Patrick development log

[Run Test 64](../README.md) · [Development through Test 62](../legacy/docs/development-log.md) · [Test 63 guide](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/29c117df4b2d65d7613ca186772b458c7974115e)

## Test 64 · December 30, 2026

The 1.0.2 road and guardrail milestone needs a visible, correct replacement on a later drive with its original mesh generation omitted. Test 64 starts by asking which Navi draws actually submit indices, which index streams recur and which ones are more common when the camera faces the target. It makes no substitutions. Performance on the RX 5500 XT remains unmeasured.

### Patrick on Navi

| Component | Active in Test 64 | Boundary |
|---|---|---|
| Render | [Deferred viewport and scissor handling](../engine/render.patch) keeps the last consecutive array of each kind within a pending state list, preserving draw and state boundaries. The launcher supports Native and Quality scale and tracks actual FSR dispatch samples. | Navi retains its RDNA1 lighting, shadows, focus and resource policies. The old VODKA depth atlas, ambient kernels and focus workaround used different pipeline contracts. |
| Mesh | [Navi batch integration](../engine/geometry.patch) groups draws by shader programs, pass, layout, fast-path flags and binding shape. The probe separately checks exact binding fingerprints within the process. | Navi owns expansion, compact indices, indirect arguments and arena allocation. A binding or shader match never licenses skipping a draw. |
| Compute | [PREP reuse](../engine/compute.patch) avoids setting identical argument addresses and fixed-size constants again inside a matching root signature and flush. Varying-length constants, dispatches, output bindings and barriers remain live. Diagnostic reports include graphics and compute submissions and waits. | Navi's translator, asynchronous compute and barriers stay active. Old shader-specific masks and byte offsets are incompatible. Queue counts do not measure GPU time. |
| Assets | [Static generation](../engine/static_gen.rs) checks complete sampled index streams against their lossless private packing. The [marker analysis](../launcher/Static.ps1) compares candidate families and topology digests across visits. | No source or material proof yet. The old packed-output archive and private depth replay remain in [legacy](../legacy/). |
| Unified | [Launcher](../launcher/Menu.ps1), [shared cache](../launcher/Shared.ps1), [preload](../launcher/Prepare-Shaders.ps1), [workload report](../launcher/Workload.ps1), PresentMon, AMD monitoring, save isolation, recovery and standalone timing work together. | Only Clean timings with a matching scale and comparable route should be used for performance claims. |

No legacy files are required at runtime. Test 63's launcher and code remain available at the [last Test 63 commit](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/29c117df4b2d65d7613ca186772b458c7974115e).

### Cache and preload

The new namespace under `Prerelease-1.0.2\SharedCache\Navi\eefd504ae699\v1` checks the full Navi source and dependency archive identifiers, console and profile. A file lock covers the session. The runtime install path stays stable for the D3D12Core identity, with freshly verified binaries per invocation. Navi keeps its adapter, driver, capture and translation checks. The runtime cache is shared between preload and both drives. Static discovery histories are separated by FSR scale. Changing a test number alone does not invalidate them.

Option 6 verifies the disposable data path and the normal runtime cache with the packaged executable. It blocks input while the queue drains and the writer flushes. **Observed** requires a successful exit, one ordered list/drain/completion sequence, matching counts, no missing shaders, input held at exit, no outstanding pipelines or writes, no reported write or host blob failures, complete catalogue framing, and evidence of a blob written or reused. A successful exit alone is insufficient. **Incomplete**, **Unconfirmed** and **Failed** require review of `preload-summary.json` and `preload-err.log`. The launcher retains the last attempt per build and scale, included as `last-preload.json` when available. Check `cache-before.json` and `cache-after.json` separately on the drive. A warmup cannot cover every future scene.

### What the diagnostic records

1. Every 31st frame, the worker aggregates batched draws. Up to 2,048 closed samples are retained. `geometry.csv` records layouts and binding returns. `families.csv` retains up to 96 families per sample. The family identifier excludes addresses, constant values and allocation order. The full binding fingerprints stay in memory.
2. Up to four selected arena batches per sample contribute up to 32 eligible draws each. After raster commands, Patrick copies the headers, indirect dispatch counts when needed, and a 128 KiB index prefix to a private readback buffer, then restores the original resource states. At most 16 staging buffers are retained. The existing list completion path reads the buffers after GPU completion. A dropped or reset list cannot supply a completed sample.
3. The worker rejects impossible instance, count and range combinations. It distinguishes empty draws, index ranges outside the readback, failed checks and fully captured streams. It generates first-use 16-bit local indices with a table of the original 32-bit IDs. It reconstructs and compares **every index** in order. The packed size includes the ID table and may exceed the source size. A return requires a later sampled frame and an exact reconstruction from the same in-memory plan. Up to 128 plans are kept. The disk report contains counts and digests, never raw vertex IDs, index buffers or GPU handles.
4. Patrick compares independent eight-second marker windows with samples on both sides. A family must occur on multiple target frames and exceed the conservative reference rate. A candidate topology must join by frame, family and time, and reference matches are excluded from the shortlist. `static-summary.json`, `static-candidates.csv`, `topology-summary.json` and `topology-candidates.csv` separate matches, losses and incomplete samples. The history keeps up to 128 keys per drive over 32 drives. Re-exporting one run cannot count it twice.
5. Read `workload.json` and `workload-windows.csv` alongside `resources.csv`, `resolution.json` and each manual `scene-summary.csv`. Check actual dimensions, missing pipelines, mesh clipping, device failures, OBS and local memory headroom. The readback and private reconstruction add diagnostic overhead.

**Next gate.** Revisit a candidate across camera turns, distances and separate launches. Prove the original visible draw and validate source contents, transforms, attributes, materials, LOD and indirect dependencies before any live substitution. A matching index stream can describe many surfaces. A nonzero argument count can still include degenerate or occluded geometry. Only a correct replacement with measured omitted work and positive net savings advances the release goal.

### Validation

[Windows runtime b7c37a340e79](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52813033272) passed 186 selected tests with four hardware tests skipped. They cover private index reconstruction, changed base and dispatch counts, same-frame duplicates, overflow, binding changes, viewport and scissor boundaries, native driver scoping and preload behavior. The [build pin](../launcher/build.json) records the verified package and executable digests.

[Launcher tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/workflows/launcher.yml?query=branch%3Aprerelease-1.0.2) exercised both Windows PowerShell 5.1 and PowerShell 7. The packaged runtime resolved the normal and disposable preload profiles and shared cache. A synthetic child tested the preload lifecycle, including warm and cold queues, incomplete catalogues, missing writes and immediate release of the settings file on error. The remaining checks cover isolated save copies, the two FSR settings, marker timing, cross-drive history, recovery and a short software Direct3D timing capture. No game files or RX 5500 XT were used. Actual on-card cache hits, visible object identity, visual regressions and frame times need the driving test.

For a reproducible source build, use the Patrick commit in the pin with the recorded Navi submodule and the [Windows workflow](../.github/workflows/engine.yml). The [build script](../Build-Patrick.ps1) applies the ordered patches to an isolated snapshot. Keep the source checkout separate from local game data and caches.

## Test 63 · December 30, 2026

The first Patrick build on Larp-Navi uses the v17.6 source, upstream RDNA1 selector and packaged RDNA1 defaults. Patrick applies its own window and startup branding, pipeline warmup controls, frame capture, FSR size reports and geometry diagnostics. The previous implementation is preserved in [legacy](../legacy/) at the [Test 62 snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/df2e20b114aa3e66f79de9a404792add76604bf7). The new build has no dependency on that tree.

### Why the geometry work restarts

Test 62 produced 49 exact matches against prior geometry, two confirmed private submissions and one matching depth comparison. Its 3,738 indexed cases still used live attributes. It recorded zero complete stored draws, zero qualified source keys and no verified road identity. The private replay happened after the game had generated its geometry. It saved no demonstrated frame time.

Navi can calculate vertex data from indices on its fast path. The packed output and private depth tests from the older renderer assume a different expansion path. Test 63 keeps Navi's rendering decisions intact. Its Diagnostic mode measures where stable inputs might exist before attempting to replace an expansion. The old asset archive is left in place. Neither mode replays that archive or skips a game draw on its evidence.

The Test 62 driving capture lasted 329.7 seconds, with OBS present and no manual segment. It averaged 20.50 FPS, with 11.40 FPS in the worst 30 seconds and a 104.04 ms P99 frame time. Only 1920×1080 output was confirmed. The internal size was unknown. Use it as diagnostic history. A fresh Clean drive is needed for a comparable baseline.

### Picture and runtime

- [Profile.cs](../engine/Profile.cs) seeds the selector with the release's `settings.rdna1.ini`. Starting with an empty folder loses tuned quality settings. The selector chooses RDNA1 Optimized on Series S, 1920×1080 FSR Native, frame generation off and the title's default cap. Patrick requests exact borderless fullscreen.
- Navi supplies its mesh emulation, shader replacements, lighting, resource management, async compute and shadow policy. Its RDNA1 preset includes dynamic LOD, reduced shadow work, low global illumination, 15% crowd and 20% traffic. Both modes use the same generated settings and cache. Earlier Patrick-specific rendering overrides remain in the archive.
- The launcher verifies the parent artifact, inner bundle, runtime, AMD helper, v17.6 archive and recorder. It stages only the selected dependency DLLs from that archive. A consistent runtime path preserves Navi's driver-specific cache identity. The launcher checks the profile and cache paths with the packaged runtime before a drive.
- Shader and pipeline data use `Test63\Cache\eefd504ae699`. Each drive has a separate save copy. Option 6 warms known pipelines against disposable data, holds input through the write queue flush and records completion evidence. It does not imply full shader coverage.

### What to check on the RX 5500 XT

| Evidence | Interpretation |
|---|---|
| `requested.ini`, `preset.txt`, `after.ini` and `resolution.json` | Compare requests with actual AMD FSR input and output dimensions. Patrick samples successful evaluations at startup and then every 600 evaluations. Missing or mixed results need investigation. |
| `cache-before.json` and `cache-after.json` | Check catalogue sizes, startup queue, missing shader counts and warm manifest status. File size alone cannot establish a cache hit. |
| `geometry-summary.json` and `geometry-layouts.csv` | Diagnostic samples batched draws every 31st frame up to 2,048 completed samples. Separate compute and full binding repeats, same-frame duplicates, evictions, overflow and dropped draws. Indirect capacity is an upper bound. |
| `events.csv` | Mark road and guardrail views separately. Note focus, shadow or lighting faults during a camera turn. Markers give times for review and cannot identify a particular draw. |
| `scene-summary.csv`, `frame-windows.csv` and `resources.csv` | Start with complete, matched Clean segments. Check worst 30 seconds, P99, slowest 1%, gaps, GPU busy time, VRAM and process memory. Sensor availability depends on the driver. |

The geometry worker keeps binding fingerprints in memory. Only per-layout totals go to disk. A local catalogue retains the top 128 classes per drive for up to 32 drives. A recurring class can identify a place to look. A safe replacement still needs matching source contents, transforms, attributes and visibility, followed by measured savings on the same route. The next checkpoint is to validate those inputs for one static object and a separate road section.

### Build and validation

[Windows build 5d23c940e3df](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52801623664) passed 179 selected tests. Four mesh tests that require a D3D12 device were skipped. [Package checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52803370325) on Windows PowerShell 5.1 and PowerShell 7 downloaded the actual artifact, ran the helper and runtime, verified matching preset files, checked isolated data paths and rejected a wrong title ID. No game files were used. RX 5500 XT behavior, picture quality, focus effects and frame rates remain unverified.

For a source build, use the Patrick revision recorded in [build.json](../launcher/build.json) and initialize `navi` with `git submodule update --init navi`. The [Windows workflow](../.github/workflows/engine.yml) pins ADLX and the Rust MSVC toolchain. Run [Build-Patrick.ps1](../Build-Patrick.ps1) in an x64 developer PowerShell with the Windows SDK, DXC and .NET Framework available. Use a clean output directory for each phase. The script checks the submodule revision, applies the [Patrick patches](../engine/), verifies the preset and fetches the pinned FidelityFX build inputs. Release uses x86-64-v3, full LTO and one codegen unit.

The live recorder test uses a short Direct3D software swap chain, without GPU or display tracking. Normal captures keep full telemetry. A quiet desktop can leave PresentMon waiting after the target has exited. Patrick closes only its own named trace in that case. Scoring requires confirmed target exit, orderly recorder shutdown, a complete time window and valid markers. Killing the recorder disqualifies the capture.

The [launcher workflow](../.github/workflows/launcher.yml) exercises capture, recovery, isolation and package installation. The Actions artifact has a 30-day retention window. A replacement build needs a new verified manifest, even when the upstream tag is unchanged.
