# Patrick development log

[Run Test 64](../README.md) · [Development through Test 62](../legacy/docs/development-log.md) · [Previous test guide](../legacy/dev/test62/README.md)

## Test 64 · Package verification

The [first Test 64 runtime](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52812152683) exercises the new launcher, preload evidence and Navi geometry diagnostics. The render and compute additions are undergoing separate [Windows validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52813033272). Use the final build identity in the test instructions for driving comparisons.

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
