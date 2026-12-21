# Development Log

Terminology: the initial 1.0.1 candidate was historically called Release Candidate 1 (RC1); the final 1.0.1 runtime was Release Candidate 2 (RC2). Historical artifact identifiers retain these abbreviations.

This log records development work and experiment outcomes that are supported by repository history, user-provided test results, and benchmark reports. It distinguishes source changes, automated validation, installation, gameplay, and measured results. A planned experiment is not a completed test; a successful build is not a gameplay pass.

## Reference hardware

RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB DDR4, AMD driver 32.0.21045.35002, Series S profile. Dynamic DXGI budget is below nominal capacity.

## Project development principles

- Patrick packages and integrates upstream projects; inherited runtime and compatibility work remains credited to its authors.
- Use Patrick 1.0.1 as the current comparison baseline. Keep experimental work on named branches.
- Preserve full shadows and the release texture-detail setting unless an experiment explicitly studies one setting in isolation.
- Do not force unsupported AMD capabilities, skip shaders, force memory placement, or trade away image quality without a separately controlled experiment.
- Use reproducible routes, same-scene video, PresentMon and runtime telemetry. Record uncertainty rather than inventing missing data.

## December 20, 2026 — final 1.0.1 runtime final release selection

Completed final 1.0.1 runtime opening: 22.53 FPS, 18.01 GPU-heavy, 13.53 worst 30s, −244 MiB minimum headroom, 5.83% at/over budget. User approved experimental release with the documented unmet targets. Final desktop pipeline pins exactly final 1.0.1 runtime and separates install/cache from previous versions. Source CI redundant closure fixed in the historical Victory workspace (no change to final 1.0.1 runtime binary). See [release notes](RELEASE-1.0.1.md).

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
| 16 initial 1.0.1 candidate | Release, Reserve, Control, Spill | 22.61 / 21.27 / 20.59 / 19.68 FPS; Release GPU-heavy 18.86 | Release best tails; budget gate not met |
| 16 final 1.0.1 runtime | Release, Reference; diagnostic Reserve, Spill, Control, Performance, Trace | 22.53 opening FPS; 18.01 GPU-heavy; 13.53 worst 30s; −244 MiB minimum headroom | 1024 MiB bounded admission reserve; prepared for final review |

*Wide was incomplete; Fit lacks PresentMon. Tests 1–3 use sampled session-watch FPS; later tests use whole-capture PresentMon averages. These are not equivalent to steady gameplay.

## December 20, 2026 — desktop validation and launcher polish

The maintainer confirmed that the Patrick.exe package works with final 1.0.1 runtime. The subsequent launcher polish moves benchmark controls into Settings, restores the VODKA NoMesh label and removes the version from the window title. The runtime is unchanged; the revised launcher requires its own validation.

## Numbered experiment history (original entries)

### Tests 1–2 — streaming budget investigation



- Test 1 established automatic-budget behavior and late-session degradation.
- Test 2 tested a 2,200 MiB stream-category target. It did not cap total dedicated VRAM and had a worse late-session sampled FPS.
- Decision: stop treating lower stream budget as a total-VRAM fix; investigate separate card-memory policy and telemetry.

### Test 3 — card-budget policy



- A 5,600 MiB card-budget policy actively moved/reclaimed copies but did not enforce a hard cap; reported card use reached 7,376 MiB.
- Hitch records contained substantial `present_ms` with low `gpu_wait_ms` in representative samples.
- Decision: stop lowering card budget and collect OS-level presentation/GPU timing evidence.

### Test 4 — first PresentMon capture



- PresentMon recorded 7,411 `vodka.exe` frames over about 7m36s; mean frame time 61.49 ms (~16.26 FPS), median 62.08 ms.
- Median GPU busy was 61.29 ms, GPU time 61.99 ms and GPU wait 0.56 ms.
- Decision: GPU execution workload became a stronger lead; this was not a matched A/B comparison.

### Test 5 — PresentMon and runtime telemetry



- 8,299 frames over about 7m32s; mean frame time 54.47 ms (~18.36 FPS), P95 85.38 ms.
- Late capture minutes degraded to approximately 11.9–15.2 FPS. Runtime telemetry showed memory pressure and shared-memory/copy activity.
- Runtime-applied FSR and two-level texture reduction make visual quality a confound.
- Decision: retain matched settings and instrument runtime + OS timings together.

### Test 6 — early distance-aware pressure



- The source patch and build/deployment workflow were developed to introduce earlier, distance-aware streaming pressure while restoring one level of texture detail relative to Tests 1–5.
- User confirmed targeted tests/build/install succeeded.
- Two gameplay runs were completed. Both still showed memory pressure; run 2 PresentMon averaged approximately 16.6 FPS across the capture, with later minutes around 11–13 FPS.
- Decision: Test 6 is the known comparison baseline, not a proven VRAM fix.

### Test 7 — allocator / residency candidate



- Evaluated upstream VODKA PR #971 on top of Test 6.
- User confirmed builder success and the installed executable hash was recorded.
- User gameplay feedback: no meaningful performance improvement and a substantial loss of graphical accuracy. Approximate memory telemetry is recorded in the report with its evidence limitations.
- Decision: negative result. Do not use Test 7 as baseline or carry its patch stack forward without a new source review.

### Test 8 — render correctness + memory diagnostics



- Historical candidate based on Test 6; superseded by later releases.
- Candidate pins Vodka Legacy development source and upstream Vodka 0.8.0, with selected visual-correctness fixes.
- LumeGX remains a separate reference branch and is deliberately not mixed into this runtime.
- Historical plan; subsequent Windows build and partial GPU capture completed. Visual corrections retained.

## Repository / process improvements

- Maintain this single development log and use the release runtime as the comparison baseline.
- Future reports must explicitly label planned, built, installed, launched and gameplay-validated states.

## Interpretation

- Tests 1–3 established that category sizing and admission targets do not hard-cap local VRAM. Test 3 report has inconsistent peak sample values (17.5 prose versus 21.9 in table); preserve this uncertainty.
- Tests 4–6 separated GPU execution workload from present pacing and established the one-level texture baseline. Test 5 had quality confounds. Test 7 rejected despite build success. Test 8 Windows build: 3,384 passed, 0 failed, 79 ignored; visual improvement preserved but late GPU cost rose.
- Test 9 captures: 6,080 frames at 13.05 FPS (p95 139.76 ms), 6,829 at 16.56 (p95 91.64 ms). Tests 10–13 studied smaller geometry chunks, packing, upload scheduling, copy reuse and residency. Results varied and do not justify claiming broad gains from individual changes.
- Test 14 Relief: 19.90 whole capture at 936p; after omitting first 120 s and last 5 s, 18.26 FPS and worst 30 s 13.23 FPS. Minimum interval headroom −493 MiB. All eight profiles went over budget. Trace instrumentation adds overhead.
- Test 15: 720p whole captures were faster, but adjusted (first 120 s and last 5 s omitted) Lean 21.84, StockLight 21.05, NoAmbient 20.71 FPS; worst interval headroom respectively −145, −91, −295 MiB. Fit lacked PresentMon. Disabling ambient did not improve headroom relative to StockLight. The packed history payload change saves only ~1.32 MiB before allocation alignment; do not equate this with total VRAM. 
- Test 16 restored 1664×936, full shadow meshes, original draw/internal scaler and one-level detail. New source changes target safe admission/reclamation, not forced live resource eviction. initial 1.0.1 candidate results are below.

## Test 16 initial 1.0.1 candidate — completed opening segments

| Profile | Whole opening FPS | GPU-heavy FPS | Worst 30s FPS | P95 ms | >100ms frames | Minimum headroom MiB | At/over budget ticks | Below 512 MiB ticks |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Release | 22.61 | 18.86 | 14.87 | 68.56 | 33 | −276 | 9.12% | 25.12% |
| Reserve | 21.27 | 18.37 | 13.50 | 73.61 | 42 | −518 | 19.80% | 63.12% |
| Control | 20.59 | 18.25 | 12.17 | 77.01 | 48 | −658 | 28.37% | 63.23% |
| Spill | 19.68 | 17.22 | 11.97 | 84.51 | 100 | −414 | 22.59% | 66.77% |

All four approximately 480 s, exit 0, no reported fatal/device-loss error. Sequence timing differs. GPU-heavy uses 10-second bins where GPU-busy time exceeds 80% of frame intervals, diagnostic only; worst 30s uses rolling presents; headroom uses interval lows against dynamic DXGI budget.

final 1.0.1 runtime strengthens bounded predicted reserve (1024 MiB, capped at one-sixth of budget), earlier fence/reference-safe retirement and slower recovery. Reference retains initial 1.0.1 candidate policy. Shared-upload ceiling remains 768 MiB. Candidate Windows build and source validation passed; subsequently hardware-tested as described below. Candidate source 5806dd798f8cc609c9e94d33e8e1f4915ab72b12; ZIP SHA256 a5c5665233fb49a3deed5a77829f92e45afcac100e505082fed4a37586682169; runtime exe SHA256 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7.


## Additional historical measurements

Test 2 shared GPU memory approximately 1,912 MiB. Test 3 hitch sample: 133.1 ms frame interval, 61.8 ms present. Test 4 P99 117.92 ms. Test 5 median 52.49 ms, P99 99.58 ms. Test 6 run 2: 7,965 frames, excluding first minute approximately 15.6 FPS, median rate 16.8 FPS, P95 99.6 ms, P99 119.0 ms. Test 7 shared memory approximately 1,894 MiB. Test 8 automated build: 3,384 passed, 0 failed, 79 ignored; shader verification passed; 16 codegen units, LTO disabled. Test 8 is historical only.

## final 1.0.1 runtime final hardware evidence

479.74 s, 10,817 frames, 10,680 memory samples, 476.37 s memory coverage; 22.53 FPS overall, 18.01 GPU-heavy, 13.53 worst 30 s, p95 72.21 ms, 45 frames above 100 ms, minimum headroom −244 MiB, 5.83% at/over budget, 21.27% below 512 MiB. No runtime ERROR, panic or device-loss lines. Experimental release exception approved; 20–30 minute soak and final official benchmark pending.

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

Historical test scripts, reports and manifests are preserved in the [pre-cleanup snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/bb30773a75d2e58b27e1bee67272665a5fea2a49). The current release scripts and pinned candidate remain active. The historical snapshot is provenance only; it is not needed to read the results above. This file is the sole maintained development log; append new experiments here using the template above. Keep raw captures outside Git and retain only sanitized metrics, source pins, decisions and evidence references. Use short-lived test branches and merge validated changes into main.

