# Development Log

## December 19, 2026 — Test 8 rebuild

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. Later RX 5500 XT capture: 12.31 FPS overall and 7.28 FPS at seconds 240–420; see Test 9.

The renamed branch is `patrick-test8`. [Testing instructions](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/README-TEST8.md) cover isolated staging, warm-up, capture and collection.

This log records development work and experiment outcomes that are supported by repository history, user-provided test results, and benchmark reports. It distinguishes source changes, automated validation, installation, gameplay, and measured results. A planned experiment is not a completed test; a successful build is not a gameplay pass.

## Project development principles

- Patrick packages and integrates upstream projects; inherited runtime and compatibility work remains credited to its authors.
- Protect the Test 6 known-good comparison baseline. Keep experimental work on named branches.
- Preserve full shadows and the Test 6 texture-detail setting unless an experiment explicitly studies one setting in isolation.
- Do not force unsupported AMD capabilities, skip shaders, force memory placement, or trade away image quality without a separately controlled experiment.
- Use reproducible routes, same-scene video, PresentMon and runtime telemetry. Record uncertainty rather than inventing missing data.

## December 20, 2026 — RC2 final release selection

Completed RC2 opening: 22.53 FPS, 18.01 GPU-heavy, 13.53 worst 30s, −244 MiB minimum headroom, 5.83% at/over budget. User approved experimental release with the documented unmet targets. Final desktop pipeline pins exactly RC2 and separates install/cache from previous versions. Source CI redundant closure fixed in the historical Victory workspace (no change to RC2 binary). See [release notes](RELEASE-1.0.1.md).

## December 20, 2026 — pre-release 1.0.1 integration

| Test | Hypothesis / profiles | Observed results in profile order | Decision |
|---|---|---|---|
| 1 | Automatic budgets | 18.8 peak sampled minute → 8.4 late; 7,321 / 6,636 MiB | Late memory pressure; baseline |
| 2 | 2,200 MiB streaming target | 17.3 peak sampled → 7.2 late; 7,420 / 6,622 MiB | Category target is not a total VRAM cap |
| 3 | 5,600 MiB card policy | 7.4–21.9 sampled; 7,408 / 6,611 MiB | Reclamation not a hard cap; pacing investigation |
| 4 | PresentMon baseline | 16.26 FPS; p95 95.26 ms; median GPU busy 61.29 ms | GPU execution workload implicated |
| 5 | Frame timing + memory | 18.36 FPS; late 11.9–15.2; 7,161 / 6,630 MiB | FSR / two-level texture reduction confound |
| 6 | Distance-aware pressure | ~16.6 FPS (run 2); late 11–13; peak ~7,271 MiB | One-level texture baseline retained |
| 7 | Allocator/residency PR #971 | No reliable FPS aggregate; ~7,284 / 6,638 MiB | Visual regression, rejected |
| 8 | Visual corrections | 12.31 FPS (443 s); 7.28 FPS in seconds 240–420 | Keep visual baseline; investigate GPU cost |
| 9 | Screen probes, memory, indexed mesh | Standard 13.05; Indexed 16.56 FPS | Indexed path promising; late pressure persists |
| 10 | Adaptive, GeometryFine, Control | 16.40 / 16.44 / 15.12 FPS | Retain geometry fine |
| 11 | Balanced, Control, Blocks32, NoPack, NoReuse | 16.46 / 16.77 / 15.96 / 15.55 / 16.27 FPS | No decisive packing-only gain |
| 12 | Async, Combined, repeat, Control, Memory, Speed, Trace, Wide | 15.18 / 14.92 / 15.88 / 16.16 / 15.22 / 16.38 / 15.47 / 18.18 FPS* | Wide incomplete; not a winner |
| 13 | Async, Core, Fine, Speed | 16.09 / 15.70 / 16.21 / 16.55 FPS | Incremental, memory still unresolved |
| 14 | AsyncFine, Async, Relief, Reserve, Ring12, Shared, Tight, Trace | 17.74 / 17.86 / 19.90 / 18.68 / 16.74 / 17.65 / 17.71 / 17.43 FPS | Relief selected at 1664×936; all exceeded budget |
| 15 | Lean, StockLight, NoAmbient, Fit | 23.69 / 22.71 / 22.75 FPS; Fit missing PresentMon | 720p demonstrates potential, ambient-off not a memory fix |
| 16 RC1 | Release, Reserve, Control, Spill | 22.61 / 21.27 / 20.59 / 19.68 FPS; Release GPU-heavy 18.86 | Release best tails; budget gate not met |
| 16 RC2 | Release, Reference; diagnostic Reserve, Spill, Control, Performance, Trace | 22.53 opening FPS; 18.01 GPU-heavy; 13.53 worst 30s; −244 MiB minimum headroom | 1024 MiB bounded admission reserve; prepared for final review |

*Wide was incomplete; Fit lacks PresentMon. The [full evidence report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-20-pre-release-1.0.1.md) distinguishes whole-capture FPS from trimmed and GPU-heavy windows, and preserves negative results. RC1 Release selected for RC2: 22.61 opening FPS, 18.86 GPU-heavy, 14.87 worst 30s, −276 MiB minimum headroom. Test 14 Relief retained 936p visual baseline; Test 15 720p showed performance potential but ambient changes did not resolve VRAM. RC2 uses a bounded 1024 MiB predicted reserve, earlier safe reclamation and slower recovery, with RC1 Reference available. Verified native build is not hardware validation. Auto opening and manual captures retained. Source integration into main is pre-release only; final launcher packaging and hardware gates remain open. See [release checklist](PRE-RELEASE-1.0.1.md).

## December 20, 2026 — desktop validation and launcher polish

The maintainer confirmed that the Patrick.exe package works with RC2. The subsequent launcher polish moves benchmark controls into Settings, restores the VODKA NoMesh label and removes the version from the window title. The runtime is unchanged; the revised launcher requires its own validation.

## Numbered experiment history (original entries)

### Tests 1–2 — streaming budget investigation

See [Test 1](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-test-1-automatic-budget.md), [Test 2](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-test-2-stream-budget-2200.md), and the [combined evidence report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-rdna1-controlled-tests-01-02.md).

- Test 1 established automatic-budget behavior and late-session degradation.
- Test 2 tested a 2,200 MiB stream-category target. It did not cap total dedicated VRAM and had a worse late-session sampled FPS.
- Decision: stop treating lower stream budget as a total-VRAM fix; investigate separate card-memory policy and telemetry.

### Test 3 — card-budget policy

See [Test 3 report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-3-present-pacing-pivot.md).

- A 5,600 MiB card-budget policy actively moved/reclaimed copies but did not enforce a hard cap; reported card use reached 7,376 MiB.
- Hitch records contained substantial `present_ms` with low `gpu_wait_ms` in representative samples.
- Decision: stop lowering card budget and collect OS-level presentation/GPU timing evidence.

### Test 4 — first PresentMon capture

See [Test 4 report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-4-presentmon-analysis.md).

- PresentMon recorded 7,411 `vodka.exe` frames over about 7m36s; mean frame time 61.49 ms (~16.26 FPS), median 62.08 ms.
- Median GPU busy was 61.29 ms, GPU time 61.99 ms and GPU wait 0.56 ms.
- Decision: GPU execution workload became a stronger lead; this was not a matched A/B comparison.

### Test 5 — PresentMon and runtime telemetry

See [Test 5 report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-5-presentmon-analysis.md).

- 8,299 frames over about 7m32s; mean frame time 54.47 ms (~18.36 FPS), P95 85.38 ms.
- Late capture minutes degraded to approximately 11.9–15.2 FPS. Runtime telemetry showed memory pressure and shared-memory/copy activity.
- Runtime-applied FSR and two-level texture reduction make visual quality a confound.
- Decision: retain matched settings and instrument runtime + OS timings together.

### Test 6 — early distance-aware pressure

See [Test 6 implementation record](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-6-implementation-plan.md) and [Test 6 baseline report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-6-baseline-for-test-8.md).

- The source patch and build/deployment workflow were developed to introduce earlier, distance-aware streaming pressure while restoring one level of texture detail relative to Tests 1–5.
- User confirmed targeted tests/build/install succeeded.
- Two gameplay runs were completed. Both still showed memory pressure; run 2 PresentMon averaged approximately 16.6 FPS across the capture, with later minutes around 11–13 FPS.
- Decision: Test 6 is the known comparison baseline, not a proven VRAM fix.

### Test 7 — allocator / residency candidate

See [Test 7 report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-7-memory-residency.md).

- Evaluated upstream VODKA PR #971 on top of Test 6.
- User confirmed builder success and the installed executable hash was recorded.
- User gameplay feedback: no meaningful performance improvement and a substantial loss of graphical accuracy. Approximate memory telemetry is recorded in the report with its evidence limitations.
- Decision: negative result. Do not use Test 7 as baseline or carry its patch stack forward without a new source review.

### Test 8 — render correctness + memory diagnostics

See [Test 8 pending report](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-8-pending.md) and [technical plan](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/TEST-8-RENDER-MEMORY-PLAN.md).

- Consolidated canonical branch: `patrick-test8`, based on Test 6.
- Candidate pins Vodka Legacy development source and upstream Vodka 0.8.0, with selected visual-correctness fixes.
- LumeGX remains a separate reference branch and is deliberately not mixed into this runtime.
- Historical plan; subsequent Windows build and partial GPU capture completed. Visual corrections retained.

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


## Repository cleanup and future testing

Historical test scripts, reports and manifests are preserved in the [pre-cleanup snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/bb30773a75d2e58b27e1bee67272665a5fea2a49). The current release scripts and pinned candidate remain active. This file is the sole maintained development log; append new experiments here using the template above. Keep raw captures outside Git and retain only sanitized metrics, source pins, decisions and evidence references. Use short-lived test branches and merge validated changes into main.

### Historical evidence index

- [2026-12-17-rdna1-controlled-tests-01-02.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-rdna1-controlled-tests-01-02.md)
- [2026-12-17-rdna1-vram-experiment-03.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-rdna1-vram-experiment-03.md)
- [2026-12-17-test-1-automatic-budget.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-test-1-automatic-budget.md)
- [2026-12-17-test-2-stream-budget-2200.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-17-test-2-stream-budget-2200.md)
- [2026-12-18-rdna1-vram-experiment-02.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-rdna1-vram-experiment-02.md)
- [2026-12-18-rdna1-vram-experiment-03.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-rdna1-vram-experiment-03.md)
- [2026-12-18-rdna1-vram-investigation-pivot.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-rdna1-vram-investigation-pivot.md)
- [2026-12-18-test-3-present-pacing-pivot.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-3-present-pacing-pivot.md)
- [2026-12-18-test-4-presentmon-analysis.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-4-presentmon-analysis.md)
- [2026-12-18-test-5-presentmon-analysis.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-5-presentmon-analysis.md)
- [2026-12-18-test-6-implementation-plan.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-18-test-6-implementation-plan.md)
- [2026-12-19-test-6-baseline-for-test-8.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-6-baseline-for-test-8.md)
- [2026-12-19-test-7-memory-residency.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-7-memory-residency.md)
- [2026-12-19-test-8-pending.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-19-test-8-pending.md)
- [2026-12-20-pre-release-1.0.1.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/2026-12-20-pre-release-1.0.1.md)
- [README.md](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/bb30773a75d2e58b27e1bee67272665a5fea2a49/docs/benchmarks/README.md)
