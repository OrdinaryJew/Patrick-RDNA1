# Development Log

## December 19, 2026 — Test 8 rebuild

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. RX 5500 XT gameplay, FPS and VRAM results remain pending.

The renamed branch is `patrick-test8`. [Testing instructions](../README-TEST8.md) cover isolated staging, warm-up, capture and collection.

This log records development work and experiment outcomes that are supported by repository history, user-provided test results, and benchmark reports. It distinguishes source changes, automated validation, installation, gameplay, and measured results. A planned experiment is not a completed test; a successful build is not a gameplay pass.

## Project development principles

- Patrick packages and integrates upstream projects; inherited runtime and compatibility work remains credited to its authors.
- Protect the Test 6 known-good comparison baseline. Keep experimental work on named branches.
- Preserve full shadows and the Test 6 texture-detail setting unless an experiment explicitly studies one setting in isolation.
- Do not force unsupported AMD capabilities, skip shaders, force memory placement, or trade away image quality without a separately controlled experiment.
- Use reproducible routes, same-scene video, PresentMon and runtime telemetry. Record uncertainty rather than inventing missing data.

## Numbered experiment history

### Tests 1–2 — streaming budget investigation

See [Test 1](benchmarks/2026-12-17-test-1-automatic-budget.md), [Test 2](benchmarks/2026-12-17-test-2-stream-budget-2200.md), and the [combined evidence report](benchmarks/2026-12-17-rdna1-controlled-tests-01-02.md).

- Test 1 established automatic-budget behavior and late-session degradation.
- Test 2 tested a 2,200 MiB stream-category target. It did not cap total dedicated VRAM and had a worse late-session sampled FPS.
- Decision: stop treating lower stream budget as a total-VRAM fix; investigate separate card-memory policy and telemetry.

### Test 3 — card-budget policy

See [Test 3 report](benchmarks/2026-12-18-test-3-present-pacing-pivot.md).

- A 5,600 MiB card-budget policy actively moved/reclaimed copies but did not enforce a hard cap; reported card use reached 7,376 MiB.
- Hitch records contained substantial `present_ms` with low `gpu_wait_ms` in representative samples.
- Decision: stop lowering card budget and collect OS-level presentation/GPU timing evidence.

### Test 4 — first PresentMon capture

See [Test 4 report](benchmarks/2026-12-18-test-4-presentmon-analysis.md).

- PresentMon recorded 7,411 `vodka.exe` frames over about 7m36s; mean frame time 61.49 ms (~16.26 FPS), median 62.08 ms.
- Median GPU busy was 61.29 ms, GPU time 61.99 ms and GPU wait 0.56 ms.
- Decision: GPU execution workload became a stronger lead; this was not a matched A/B comparison.

### Test 5 — PresentMon and runtime telemetry

See [Test 5 report](benchmarks/2026-12-18-test-5-presentmon-analysis.md).

- 8,299 frames over about 7m32s; mean frame time 54.47 ms (~18.36 FPS), P95 85.38 ms.
- Late capture minutes degraded to approximately 11.9–15.2 FPS. Runtime telemetry showed memory pressure and shared-memory/copy activity.
- Runtime-applied FSR and two-level texture reduction make visual quality a confound.
- Decision: retain matched settings and instrument runtime + OS timings together.

### Test 6 — early distance-aware pressure

See [Test 6 implementation record](benchmarks/2026-12-18-test-6-implementation-plan.md) and [Test 6 baseline report](benchmarks/2026-12-19-test-6-baseline-for-test-8.md).

- The source patch and build/deployment workflow were developed to introduce earlier, distance-aware streaming pressure while restoring one level of texture detail relative to Tests 1–5.
- User confirmed targeted tests/build/install succeeded.
- Two gameplay runs were completed. Both still showed memory pressure; run 2 PresentMon averaged approximately 16.6 FPS across the capture, with later minutes around 11–13 FPS.
- Decision: Test 6 is the known comparison baseline, not a proven VRAM fix.

### Test 7 — allocator / residency candidate

See [Test 7 report](benchmarks/2026-12-19-test-7-memory-residency.md).

- Evaluated upstream VODKA PR #971 on top of Test 6.
- User confirmed builder success and the installed executable hash was recorded.
- User gameplay feedback: no meaningful performance improvement and a substantial loss of graphical accuracy. Approximate memory telemetry is recorded in the report with its evidence limitations.
- Decision: negative result. Do not use Test 7 as baseline or carry its patch stack forward without a new source review.

### Test 8 — render correctness + memory diagnostics

See [Test 8 pending report](benchmarks/2026-12-19-test-8-pending.md) and [technical plan](TEST-8-RENDER-MEMORY-PLAN.md).

- Consolidated canonical branch: `patrick-test8`, based on Test 6.
- Candidate pins Vodka Legacy development source and upstream Vodka 0.8.0, with selected visual-correctness fixes.
- LumeGX remains a separate reference branch and is deliberately not mixed into this runtime.
- At the time of this entry the user is building Test 8. No build success or gameplay result is claimed.

## Repository / process improvements

- A single canonical Test 8 branch and quick-start path were established.
- Numbered experiment reports and an index are maintained under `docs/benchmarks/`.
- Future reports must explicitly label planned, built, installed, launched and gameplay-validated states.

## Experiment entry template

Use this template for future tests:

- Date / branch / commit:
- Hypothesis and single variable changed:
- Source pins and patch list:
- Build/test/install result:
- Runtime executable size and SHA-256:
- GPU / driver / CPU / RAM / Windows / game build:
- Effective runtime profile and graphics settings:
- Save, route, scene, camera, cache state and capture duration:
- Evidence filenames (manifest, log, PresentMon CSV, video):
- FPS and frame-time statistics (mean, median, P90/P95/P99, per-minute trend):
- GPU busy/time/wait and CPU timing:
- Dedicated/shared memory versus DXGI budget; pool/residency data:
- Visual assessment (terrain, lighting, shadows, reflections, geometry, texture detail):
- Regressions / confounders / missing evidence:
- Decision: Keep / Revert / Investigate / Pending

## Measurement rules

- Use equivalent scene, route, camera, duration, settings, cache state and instrumentation for comparisons.
- Separate cold shader/pipeline compilation from warm steady-state runs.
- Exclude menus/loading/shutdown from gameplay metrics and state when they could not be excluded.
- Distinguish per-frame samples, per-minute session-watch values and whole-capture aggregates.
- Preserve raw footage, game assets, saves and unredacted logs outside Git. Commit only sanitized reports.
