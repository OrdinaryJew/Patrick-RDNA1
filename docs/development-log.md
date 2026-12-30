# Development Log

Terminology: the initial 1.0.1 candidate was historically called Release Candidate 1 (RC1); the final 1.0.1 runtime was Release Candidate 2 (RC2). Historical artifact identifiers retain these abbreviations.

This log records development work and experiment outcomes that are supported by repository history, user-provided test results, and benchmark reports. It distinguishes source changes, automated validation, installation, gameplay, and measured results. A planned experiment is not a completed test; a successful build is not a gameplay pass.

## Project goal — December 21, 2026

Patrick aims to match Xbox Series S visual quality and gameplay performance on RDNA1. The target is 30 rendered FPS in typical gameplay. Compare image detail, lighting, shadows and motion stability against console footage from matching scenes. Report driving and combat separately, including sustained lows and frame times. Exclude startup and generated frames from the gameplay average.

Patrick 1.0.1 remains the baseline. The Series S profile name alone does not establish parity. For a resolution comparison, keep the Release settings fixed and vary only the resolution on the same saved route. The existing 720p Performance preset also changes draw and upscaler scales, texture detail, ambient shading and memory policy.

## Roads and guardrails for 1.0.2

On December 30, 2026, the release goal was set for two asset types. Patrick must locate roads and guardrails, generate PC-optimized assets locally and use them in the live scene in place of mesh emulation. **All mesh-emulation work associated with the replaced assets must be eliminated.** Expansion to other static asset types begins in prerelease 1.0.3 once both paths work.

Track the following evidence separately for roads and guardrails.

| Milestone | Evidence to record |
|---|---|
| Identify the asset | Confirm the visible object across camera angles. Check road surfaces and guardrails independently, including where they appear together. |
| Generate locally | Build reusable vertex and index data and the inputs needed for shading. Verify reuse across frames and launches. |
| Replace the live draw | Select the local asset before emulation starts. Verify coverage, depth, materials, shadows and detail transitions in the displayed scene. |
| Eliminate emulation | Trace CPU setup and GPU work for the replaced assets. Verify zero remaining emulation for preparation, expansion, compaction and any dependent passes. Account for work shared with other objects separately. |
| Measure the result | Report identified, replaced, missed and fallback draws for each asset type. Compare matched drives with and without replacement, including the cost of local generation and rendering. |

Keep the original path available when inputs cannot be verified. Count each fallback as remaining work. Cached indices with live attributes, private depth comparisons and draws that still run the original expansion do not qualify as full replacements.

**Status at Test 62.** [Test 60](#test-60-driving-results) found four surface models with repeated private geometry matches at the probe. No road or guardrail has been confirmed in the displayed scene. [Test 61](#test-61-implementation) adds original draw sample counts and an independent search for guardrail shapes. [Test 62](#test-62-implementation) carries these checks into the FSR and native profiles. Both asset types still have zero verified full replacements.

## Reference hardware

RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB DDR4, AMD driver 32.0.21045.35002, Series S profile. Dynamic DXGI budget is below nominal capacity.

## Project development principles

- Patrick packages and integrates upstream projects; inherited runtime and compatibility work remains credited to its authors.
- Use Patrick 1.0.1 as the current comparison baseline. Keep experimental work on named branches.
- Preserve full shadows and the release texture-detail setting unless an experiment explicitly studies one setting in isolation.
- Do not force unsupported AMD capabilities, skip shaders, force memory placement, or trade away image quality without a separately controlled experiment.
- Use reproducible routes, same-scene video, PresentMon and runtime telemetry. Record uncertainty rather than inventing missing data.

## December 20, 2026 — Patrick 1.0.1 runtime selection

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

## Numbered experiment history and implementation details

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

### Test 9 — indexed mesh unpack and screen-probe optimizations

**Implementation.** Continued Test 8's visual corrections while investigating screen-space probes, memory-pressure behavior and the mesh-emulation cost. Compared a Standard path against an Indexed path using ordered indexed unpack and compaction; the goal was real frame intervals at or below 50 ms through the outdoor transition, not generated-frame FPS.

**Build evidence.** The pinned Windows candidate recorded 3,391 passing tests, 79 ignored and zero failures; its package and executable identities were pinned. This is source/build validation, not proof of gameplay correctness.

**Hardware evidence.** Standard: 6,080 presents, **13.05 FPS**, P95 frame interval **139.76 ms**. Indexed: 6,829 presents, **16.56 FPS**, P95 **91.64 ms**. Different sequence timing and continuing memory pressure prevent a general same-scene gain claim.

**Decision.** Indexed/compact was promising enough to carry into Test 10; investigate sustained GPU cost, VRAM residency and visual correctness further.

### Test 10 — adaptive residency and fine-grained geometry

**Implementation.** Built on Test 9 Indexed + Compact. Introduced an adaptive memory-pressure policy and tested finer geometry allocations. The profiles were **Adaptive**, **GeometryFine**, **Control**, with additional MeshDelta and Standard diagnostic switches. Control approximated the earlier memory policy on the new executable and telemetry.

**Build evidence.** Windows candidate: 3,396 passing tests, zero failures, 79 ignored. The executable and four patch digests matched the build report; 292 shader-pack files matched the Test 9 candidate byte for byte. Those checks do not establish identical rendering.

**Hardware results (whole capture, profile order).** Adaptive **16.40 FPS**, GeometryFine **16.44 FPS**, Control **15.12 FPS**. The two adaptive variants were close; no large FPS gain was established.

**Decision.** Retain GeometryFine for the next allocator experiments, without asserting that smaller geometry blocks independently solved the memory issue.

### Test 11 — bounded allocation, reuse, packing and block size

**Implementation.** Kept Test 10 GeometryFine rendering and investigated VRAM allocation/reclamation: responsive headroom, earlier idle cleanup, small-copy reuse, alias packing and **16 MiB texture blocks**. Compared **Balanced**, **Control**, **Blocks32**, **NoPack**, and **NoReuse**. Control restored prior cleanup/packing/block policy; the variants isolated 32 MiB blocks, original alias layout and old copy routing.

**Build evidence.** The Windows candidate recorded 3,398 passing tests, zero failures, 79 ignored. All 292 shader files matched Test 10, and executable/patch hashes were checked.

**Hardware results (whole capture).** Balanced **16.46 FPS**; Control **16.77 FPS**; Blocks32 **15.96 FPS**; NoPack **15.55 FPS**; NoReuse **16.27 FPS**. Balanced did not outperform Control in this capture. Block size, packing and reuse interact with scene and memory pressure.

**Decision.** No decisive packing-only or allocation-only win; proceed to isolate upload and synchronization paths rather than treating the combined policy as a proven FPS improvement.

### Test 12 — upload scheduling, mesh scratch and GPU synchronization

**Implementation.** Evaluated **Combined** (memory changes, smaller scratch allocation, binding reuse, scoped barriers and reduced timing overhead) against **Control** (Test 11-style policy), **Memory** (memory changes without the newer synchronization path), **Speed** (binding/barrier/timing changes with prior memory policy), **Trace** (extra GPU timing), **Wide** (earlier 16-slot scratch pool) and **Async** (private texture-upload path). One additional Combined repeat measured run variability.

**Build evidence.** Windows candidate: 3,401 tests passed, zero failures, 79 ignored; the 292 packaged shader files matched Test 11. The archive and executable were hash-checked.

**Hardware results (whole capture in the recorded order).** Async **15.18 FPS**; Combined **14.92 FPS**; Combined repeat **15.88 FPS**; Control **16.16 FPS**; Memory **15.22 FPS**; Speed **16.38 FPS**; Trace **15.47 FPS**; Wide **18.18 FPS**. **Wide was incomplete**, so 18.18 FPS is not a comparable win. Trace adds measurement overhead.

**Decision.** No reliable overall gain from Combined. Keep potentially useful upload/synchronization paths as separately controlled candidates; do not promote Wide's interrupted capture.

### Test 13 — geometry placement, responsive waits and memory cleanup

**Implementation.** **Core** combined responsive retry/wake behavior, bounded geometry placement, streamlined binding checks, pressure-sensitive cache cleanup and 16 target-adapter scratch slots. **Speed** used prior pager waits and geometry-placement behavior. Diagnostic variants included **NoWake**, **FirstFit**, **Async**, **Fine**, **Trace** and **Recompute** (alternate indexed-vertex work; visual-correctness risk).

**Build evidence.** The candidate passed 3,404 tests, zero failed, 79 ignored. All 292 shader files matched Test 12, and seven patch digests plus the executable/archive identities were checked.

**Hardware results (whole capture).** Async **16.09 FPS**; Core **15.70 FPS**; Fine **16.21 FPS**; Speed **16.55 FPS**. These small differences do not establish a reliable win for any single modification, especially without strict scene matching.

**Decision.** Carry forward fine-grained residency/geometry ideas for memory testing, while preserving correct rendering; avoid promoting the experimental Recompute path without gameplay validation.

### Test 14 — earlier residency pressure and quality-preserving relief

**Implementation.** Tested **AsyncFine**, **Async**, **Relief**, **Reserve**, **Ring12**, **Shared**, **Tight** and **Trace**. Reserve moved memory-pressure response earlier; AsyncFine combined asynchronous uploads with finer geometry and alias packing; Ring12 reduced mesh concurrency; Shared explored bounded host-memory uploads; Tight changed a streaming-category input. **Relief** requested **1664 × 936** while retaining full shadow meshes, FSR and one-level texture reduction. Trace added GPU timing and was diagnostic only.

**Build evidence.** Windows candidate: 3,408 passing tests, zero failed, 79 ignored; 292 packaged shaders matched Test 13. Automated staging and capture validation used mock/synthetic inputs, not hardware gameplay.

**Hardware results (whole captures, in profile order).** AsyncFine **17.74 FPS**; Async **17.86 FPS**; Relief **19.90 FPS**; Reserve **18.68 FPS**; Ring12 **16.74 FPS**; Shared **17.65 FPS**; Tight **17.71 FPS**; Trace **17.43 FPS**. For Relief, the adjusted capture (first 120 seconds and final 5 seconds excluded) was **18.26 FPS**, worst rolling 30 seconds **13.23 FPS**, minimum sampled headroom **−493 MiB**.

**Decision.** Select Relief as the **936p image-quality comparison** for Test 16. **Every Test 14 profile exceeded the local DXGI budget** at some sampled point, so the 512 MiB headroom goal remained unmet; Trace's added overhead precludes ranking it as an ordinary performance run.

### Test 15 — 720p performance tradeoffs and ambient-memory test

**Implementation.** Investigated a **1280 × 720** Fit path with FSR, reduced draw/internal scales, two-level texture reduction and adjusted lighting targets. **StockLight** restored original staged shadow/reflection/volumetric settings; **Lean** further reduced internal/draw scale and allowed bounded shared uploads; **NoAmbient** disabled both ambient fallbacks for diagnosis. Optional Quality, Safe, Control and Trace profiles were not all validly captured. These tests deliberately traded detail for GPU/memory cost and were **not** quality-equivalent to the 936p baseline.

**Build evidence.** The Windows package validated 292 shader files, including 210 DXIL containers, with zero selected Rust-test failures and 79 ignored tests. This did not prove image quality.

**Hardware results (whole opening captures).** Lean **23.69 FPS**; StockLight **22.71 FPS**; NoAmbient **22.75 FPS**. **Fit lacked a usable PresentMon capture**, so no measured Fit FPS is reported. Adjusted FPS, excluding first 120 seconds and final 5 seconds: Lean **21.84**, StockLight **21.05**, NoAmbient **20.71**. Minimum sampled interval headroom respectively **−145**, **−91**, **−295 MiB**.

**Decision.** A lower-resolution/quality path demonstrated frame-rate potential, but did **not** establish a true VRAM fix. Disabling ambient shading did not improve memory headroom compared with StockLight and risked missing lighting/reflections. The separately packed ambient-history payload saved only about **1.32 MiB before allocation alignment**, not hundreds of MiB of total VRAM. Return to **1664 × 936** and quality-preserving memory management in Test 16.

## Repository / process improvements

- Maintain this single development log and use the release runtime as the comparison baseline.
- Future reports must explicitly label planned, built, installed, launched and gameplay-validated states.

## Interpretation

- Tests 1–3 established that category sizing and admission targets do not hard-cap local VRAM. Test 3 report has inconsistent peak sample values (17.5 prose versus 21.9 in table); preserve this uncertainty.
- Tests 4–6 separated GPU execution workload from present pacing and established the one-level texture baseline. Test 5 had quality confounds. Test 7 rejected despite build success. Test 8 Windows build: 3,384 passed, 0 failed, 79 ignored; visual improvement preserved but late GPU cost rose.
- Test 9 captures: 6,080 frames at 13.05 FPS (p95 139.76 ms), 6,829 at 16.56 (p95 91.64 ms). Tests 10–13 studied smaller geometry chunks, packing, upload scheduling, copy reuse and residency. Results varied and do not justify claiming broad gains from individual changes.
- Test 14 Relief: 19.90 whole capture at 936p; after omitting first 120 s and last 5 s, 18.26 FPS and worst 30 s 13.23 FPS. Minimum interval headroom −493 MiB. All eight profiles went over budget. Trace instrumentation adds overhead.
- Test 15: 720p whole captures were faster, but adjusted (first 120 s and last 5 s omitted) Lean 21.84, StockLight 21.05, NoAmbient 20.71 FPS; worst interval headroom respectively −145, −91, −295 MiB. Fit lacked PresentMon. Disabling ambient did not improve headroom relative to StockLight. The packed history payload change saves only ~1.32 MiB before allocation alignment; do not equate this with total VRAM. 
- Test 16 restored 1664×936, full shadow meshes, original draw/internal scaler and one-level detail. New source changes target safe admission/reclamation, not forced live resource eviction. The initial 1.0.1 candidate results are below.

## Test 16 — initial 1.0.1 candidate opening captures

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

## Patrick 1.0.1 — final runtime hardware evidence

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


### Retired legacy packaging and Test 6 utilities

Removed the superseded bootstrapper, its workflow, old VodkaNoMesh packaging/update utilities, and Test 6 build/settings/restore/diagnostic scripts from the active tree. The release builder and benchmark scripts remain. The [original runtime build](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/5806dd798f8cc609c9e94d33e8e1f4915ab72b12) preserves the candidate tooling. Historical files are recoverable from the [prior snapshot](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/0dee98a170c5e0ada6540fe8202a3c1bc65cf867).

## December 21, 2026 — Patrick 1.0.1 final launcher and restored-save benchmark

Maintainer reports successful final executable build and launcher functionality, including restored save. Release profile, Indexed mesh, 1664 × 936; pinned runtime build report executable SHA-256 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7. The automatic segment is named Opening by the recorder, but the maintainer drove from a restored save; classify it as free roam, not a matched opening sequence.

Free roam: 9,420 memory samples, 476.38 s coverage, peak local usage 5,628 MiB. Coarser probe summary reports 457 MiB minimum; use the more conservative interval minimum of 334 MiB. Minutes 4–8 average 13.59, 15.15, 13.98, 15.60, 14.68 FPS; first minutes have low GPU activity. No runtime errors or panic/device loss. A later raw-log review found one host policy refusal. Descriptor, ambient, indirect execution, ray-tracing capability and hitch warnings remain. PresentMon emitted a non-elevated privilege warning but captured one primary swapchain with validated full span. No video supplied. Routes differ and are not an A/B comparison. The 512 MiB target and demanding-scene FPS target remain unmet; long soak and other hardware validation outstanding. Maintainer approved experimental release, not stable quality parity.

### Benchmark interpretation correction — December 21

Independent raw PresentMon recalculation confirms whole-capture rates of 22.53 and 19.80 FPS, but the first three minutes have low GPU activity. Using elapsed time 180–480 s, opening is 18.51 FPS and restored-save free roam is 14.60 FPS (frame count divided by summed present intervals). Display-change interval rates are 18.48 and 14.60 FPS respectively. GPU-heavy proxies remain 18.01 and 14.52 FPS. Free-roam minute 4–8 rates range 13.59–15.60 FPS. Use these sustained proxies for public gameplay claims; exact scene boundaries are unverified. Memory measurements unchanged and cover the full capture. Earlier whole-capture results remain historical, not gameplay-only comparisons.


### December 21 — final launcher polish (runtime unchanged)

- Shader preparation uses the pinned script in a hidden, non-interactive child process. The launcher drains stdout/stderr concurrently, displays activity and a recent output line in Settings, and writes a diagnostic log to the persistent UserData/ShaderLogs directory. A preparation receipt is written only after successful exit. Game launch and update installation are blocked while preparing; keep the launcher open until completion.
- Release-mode benchmark export names now use `Patrick v1.0.1 - yyyy-MM-dd HH-mm-ss-fff log.zip`; historical test-mode names and benchmark contents, capture timing and scoring are unchanged. Collision handling avoids overwriting existing exports.
- Distribution remains a single self-contained Patrick.exe. Keep the locally generated SHA-256 as a maintainer record; the existing updater checks GitHub's asset digest, including in v1.0.0. No checksum sidecar upload is needed if the uploaded asset has the expected digest.
- Added Windows regression fixtures for both output pipes, success/error exit codes, and versioned/legacy log names. Final desktop CI and a maintainer smoke test are required before publication. No native runtime, shader replacement pack, game profile or memory policy changes.

**Automated results:** [Desktop package validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742435917) and [profile/source policy validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742436032) passed on launcher commit `a8e66b6756e712f84f7c0fd27f4b1b28bcc55c96`. PowerShell syntax, versioned log paths/collisions, WPF compilation, hidden worker stdout/stderr and exit codes, pinned runtime packaging, two installer launches and checksum passed. [Inherited Victory CI](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742435905) still fails strict Clippy with 10 diagnostics in the unbundled GPU crate; later tests are skipped. Real GPU shader preparation and the interactive ZIP-export smoke test still require the maintainer; the earlier hardware benchmark figures are unchanged.


## December 21 — final release benchmark summary and maintainer sign-off

Maintainer confirms the final launcher changes work. The last code changes were launcher-only; these benchmarks use the identical pinned native runtime, not a new GPU test after the final launcher polish. Rechecked both original ZIPs: `Patrick-Test16-Results-20261220-224852-653-Release.zip` (opening scenes) and `Patrick-Test16-Results-20261221-010324-682-Release.zip` (restored-save driving; recorder labels it Opening). Both have the same runtime executable SHA-256 and complete PresentMon spans. Retain the raw ZIPs privately.

### Final Test 16 / Patrick 1.0.1 benchmarks

**Test system:** AMD Radeon RX 5500 XT (8 GB VRAM), Ryzen 5 3600, 32 GB DDR4, Windows 11, AMD driver 32.0.21045.35002. Both runs used the final release runtime (5806dd79), Series S profile, Indexed mesh, Release preset at **1664 × 936**. The second run loaded a restored save and the maintainer drove around in free roam.

**In-game driving experience: approximately 12–13 FPS on the maintainer's system**, as observed during driving. PresentMon's measured later five-minute average was 14.60 FPS; this includes variable workloads and is not a driving-only average.

#### Frame rate and frame pacing

| Metric | Opening scenes | Free roam — driving from restored save |
|---|---:|---:|
| Observed average FPS while driving (maintainer estimate) | Not applicable | **~12–13 FPS** |
| Average FPS (later 5 minutes) | **18.51** | **14.60** |
| Worst sustained FPS (30-second average) | 13.53 | 13.03 |
| Best sustained FPS (30-second average) | 25.37 | 16.07 |
| High-demand FPS (GPU-heavy windows) | 18.01 | 14.52 |
| Lowest / highest one-second FPS (later 5 minutes) | 10 / 30 | 7 / 30 |
| Whole 8-minute average, including low-activity startup | 22.53 | 19.80 |
| 95th-percentile frame time (later 5 minutes; lower is better) | 77.54 ms | 86.05 ms |
| 99th-percentile frame time (later 5 minutes) | 93.55 ms | 94.69 ms |
| Frames taking over 100 ms (whole capture) | 45 | 30 |
| Capture duration | 479.74 s | 479.49 s |

The first three minutes had low GPU activity and inflated the whole-capture FPS; use the later five-minute figures for a representative gameplay proxy and the observed driving figure for the maintainer's driving experience. Worst/best sustained FPS use rolling 30-second present counts in the later five minutes, not instantaneous FPS. High-demand FPS is the average in complete 10-second windows with GPU busy above 80% (28 opening windows; 29 free-roam windows), not a separately timed demanding scene. Scene boundaries are inferred from telemetry; no matching video/scene markers were supplied.

#### VRAM and system memory

| Metric | Opening scenes | Free roam — driving from restored save |
|---|---:|---:|
| Average local VRAM usage (later 5 minutes; sampled estimate) | 5,779 MiB (5.64 GiB) | 5,317 MiB (5.19 GiB) |
| Peak local VRAM usage (whole capture) | 6,433 MiB (6.28 GiB) | 5,628 MiB (5.50 GiB) |
| Reported local VRAM budget range | 6,185–7,383 MiB | 5,962–7,383 MiB |
| Worst VRAM budget headroom (negative = over budget) | **−244 MiB** | **+334 MiB** |
| VRAM at/over budget (whole capture) | 5.83% | **0%** |
| VRAM at/over budget (later 5 minutes) | 11.29% | **0%** |
| Below 512 MiB VRAM headroom (whole capture) | 21.27% | 6.41% |
| Below 512 MiB VRAM headroom (later 5 minutes) | 40.89% | 13.26% |
| Peak reported non-local GPU memory | 1,668 MiB | 1,529 MiB |
| Minimum available system RAM | 9,726 MiB | 7,790 MiB |
| Estimated peak system-wide RAM in use | 22.43 GiB | 24.32 GiB |
| Minimum system commit headroom | 8,512 MiB | 7,798 MiB |
| Memory telemetry coverage | 476.37 s / 10,680 ticks | 476.38 s / 9,420 ticks |
| Logged runtime errors / panic or device loss | 0 / 0 | 0 / 0 |

Memory values are from complete sampled intervals within the capture. The later-window VRAM averages are duration-weighted estimates from interval-end local-usage samples, not full per-frame VRAM measurements. Budget can change during play; peak usage and minimum budget need not occur together. Headroom is the interval minimum rather than an endpoint; percentages use telemetry ticks, not elapsed time. Non-local GPU memory is not dedicated VRAM; available system RAM and commit room are system-wide figures, not the game's private RAM usage. Estimated peak RAM in use subtracts minimum available RAM from the reported total physical RAM (32,693 MiB).

The free-roam run stayed under the reported GPU budget, but opening scenes still exceeded it and neither workload consistently met the 512 MiB headroom target. The scenes differ, so these are not a controlled A/B performance or memory comparison. Compatibility warnings remain despite no recorded fatal errors. Results are specific to this hardware and build; there is no FPS or stability guarantee.

#### Additional diagnostic measurements

| Metric (whole capture) | Opening scenes | Free roam driving |
|---|---:|---:|
| Presents recorded | 10,817 | 9,493 |
| Whole-capture P95 / P99 frame time | 72.21 / 86.91 ms | 82.62 / 92.94 ms |
| Whole-capture lowest / highest one-second FPS (includes startup) | 3 / 31 | 4 / 30 |
| Peak sampled local pool size | 3,751 MiB | 2,694 MiB |
| Peak sampled geometry | 1,220 MiB | 775 MiB |
| Peak sampled streamed | 1,364 MiB | 986 MiB |
| Peak sampled texture | 987 MiB | 926 MiB |
| Peak sampled alias pool | 1,148 MiB | 1,184 MiB |
| Peak sampled copies | 566 MiB | 504 MiB |
| Peak adaptive extra reserve | 1,024 MiB | 718 MiB |
| Reported paging failures (max counter) | 0 | 0 |
| Reported pool refusals (max counter) | 0 | 0 |

The individual allocation peaks may overlap or occur at different times; do not sum them as total GPU memory. FPS recalculated from counts and summed present intervals in elapsed-time window 180–480 s; 1-second bins use complete seconds relative to the first recorded present, and rolling 30-second extrema include only complete later-window seconds. P95/P99 use the nearest-rank frame interval. For memory, include only intervals fully contained in the relevant window with positive tick count and duration, calculate peak from PeakMiB, minimum from LowMiB, percentages from tick counters, and estimate later local usage from LocalMiB weighted by IntervalMs. The reported ~12–13 FPS remains a maintainer estimate specific to driving; it is not substituted for a measured PresentMon mean. All numbers and interpretation above supersede the less detailed public benchmark summary; historical test results are retained.

## December 21, 2026 — 1.0.2 Test 1

**Status** — Experimental. [Setup and comparison protocol](../dev/test1/README.md). The published 1.0.1 executable remains the reference. The new baseline includes diagnostic counters, so measure its overhead against 1.0.1 before attributing small differences to a patch.

**Reports from the maintainer** — On the 1.0.1 mission playthrough, driving was about 12–15 FPS and close-up cinematics about 25–30 FPS. Shadows looked incorrect, scenery brightness changed with viewing angle and activating Jason’s focus while aiming produced a scrambled screen. These are observations from a separate session. No synchronized recording of that glitch was supplied.

**Evidence** — Of 42 local ZIPs reviewed, 40 contained PresentMon captures. Short and unmatched runs are unsuitable for ranking. On the final two Test 16 files, using the primary vodka.exe swapchain in the 180–480 second window, mean GPU busy / present interval was 50.93 / 54.01 ms in opening scenes and 67.32 / 68.49 ms in free roam. GPU busy time was about 98.3% of the latter interval. Present waits overlap GPU activity. Adding them would double-count time. The free-roam run stayed below the local memory budget. Investigate GPU cost first while preserving memory monitoring.

The raw free-roam log contains a descriptor capacity warning, refused buffer views, dropped indirect signatures and five ambient roles that reported a skipped fallback. Some warnings are rate-limited. The first warning for a role does not count every missed dispatch. The raw log also reports one refused rpcrt4.dll request across a wrapped line. This corrects the earlier zero-refusals statement. No change is proposed to host policy. No warning by itself establishes the cause of the aiming glitch.

**Source review** — Screened 89 GitHub repository READMEs (59 distinct texts) returned by six searches for Vodka RDNA, Vodka Legacy, LARP AMD, LARP NoMesh, Victory RDNA1 and GTA VI RDNA1. This was a bounded review with overlapping forks. Investigated the pinned [Legacy recipe](https://github.com/cgz12345/vodka-legacy/tree/5df866d324069c4991508f8d14d1492eebae852e), [Vodka source](https://github.com/skuza-oss/vodka/tree/7fc1ea06e380a0159d895c24743615d24f23bcdc), [RX 5500 XT fork](https://github.com/jrdev95/vodka-legacy-RX5500XT), [Larp-Navi](https://github.com/kazin1898/Larp-Navi) and [LumeGX](https://github.com/gabztoo/LumeGX-RDNA1). The latter projects suggest checking local-light masks, exposure and indirect argument integrity. Larp-Navi reports a per-lane root-constant issue on the 5500 XT. Our pinned mesh path does not contain that PREP_FAST_BATCH implementation. Preserve draw order and avoid adopting an unrelated batch shader or an unverified replacement pack. Test 1 adds original Rust/HLSL changes over the pinned source and reuses existing CPU, card-zone and PresentMon facilities.

**Decision** — Compare one change at a time. Keep the 512 MiB headroom goal, full shadow draws and generated frames off. Require repeated route data and visual inspection before promoting any experiment. Avoid estimating mission performance from menus, short cinematics or diagnostic timing runs. Keep future tests in dev/test2, dev/test3 and so on on this same branch.

### Test 1 hardware findings, December 21

The RX 5500 XT 8 GB / Ryzen 5 3600 / 32 GB system covered all ten scenarios. The route, time spent loading and camera varied. These figures establish ranges, not a performance ranking.

| Capture | Observation | Test 2 decision |
|---|---|---|
| A1 profiled driving | 4,647 presents in five minutes, 15.49 FPS. GPU busy averaged 63.57 ms per 64.57 ms interval. Mesh compute, raster and compaction reported 10.10, 9.90 and 1.36 ms. Timing zones can overlap. | Prioritize mesh work. Keep GPU timing optional. |
| B1 / B2 | Automatic GPU-heavy windows averaged 15.27 FPS in both. Scale rendered at 853×480 for 1280×720 output. The other logged T1 profiles rendered at 1109×624 for 1664×936. B1 lacks a manual segment. B2's manual segment lasted 134.82 s. | Measure the actual render size, separate startup and require complete matched manual segments. |
| B3 mesh | 13.51 FPS across 299.79 s, 2,325,855 graphics root reuse events and a denser workload than A1. Lower cost has yet to be demonstrated. | Test compute root reuse separately from visual fixes. Retain indexed drawing. |
| C1 / C2 / C3 | C1 was partial. The orange bedroom darkened as the green curtains left view on both Light and Shadow. Shadow recorded about 3,796 batches/frame versus 882 on Light in different scenes. | Remove per-draw flushing from new trials. Try bounded indirect light and raster bounds changes separately. |
| D1 / D2 / D3 | Green and magenta bands persisted on foot and in a vehicle with aim vignette or depth of field independently disabled. The runtime confirmed both overrides. | Keep both defaults. Identify pixel and compute bind differences near focus markers. |

The reviewed driving runs kept at least 1,009 MiB of local budget headroom at the sampled lows. This measures VRAM. The reports did not establish comparable private process RAM savings. Keep the Release memory policy, sample both working set and private bytes, and check memory pressure during the same drive. The earlier camera-missing counter also counts passes where lookup was deliberately skipped.

### Test 2 candidate, December 21

[Run guide and trial matrix](../dev/test2/README.md). The original 1600×900 request was corrected on December 22. Reference stays at 1664×936. All experiments run over the Test 1 source through an incremental patch. Test 1's Light, Shadow, Focus and Depth overrides remain off in Test 2. The 1.0.1 installation provides pinned support files.

- Throughput extends exact graphics root reuse to compatible compute bindings across pipeline switches. It refreshes output UAVs, bounds the indirect-argument resource list by the mesh ring, retains the global barrier on unknown resources and writes zero indices for already culled primitives. Measure actual barrier fallback counts, CPU submission and rendered frames.
- Room caps the additional diffuse contribution from the room mean, rejects invalid history and limits the decay of bounced light across adjacent frames. Inspect dark interiors and transitions outdoors for residual glow or loss of contrast.
- Atlas finishes deferred depth work on changed viewport or scissor bounds for square depth-only targets. All cascades stay enabled. The bounds heuristic can also catch other depth passes.
- Trace samples selected shader bindings around gameplay markers. It collects metadata only. The focus corruption's cause remains open. Distinguish absent, unrequested and rejected cameras, refused buffer SRVs/UAVs, singleton batches and synchronization scope.
- Automatic capture covers startup. Manual captures provide the comparison. Archive creation checks file counts before exposing the ZIP. Keep the release target at 30 rendered FPS with Series S visual quality. Require repeatable improvements and visual review before promotion.

[Windows build 50925067455](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50925067455) produced the [pinned Test 2 runtime](../dev/test2/build.json) from ca0f71a7. Native test summaries totalled 3,415 passed, zero failed and 79 ignored. The shader checks compile the mesh, room mean and diffuse resolve code with the Windows SDK. Gameplay on RDNA1 requires a separate hardware run.

### December 22, 2026 — Test 2 Control output correction

The runtime rejected 1600×900 and used the saved 1920×1080 output with 1280×720 internal rendering. The manual capture covered 268.2 of 300 seconds, averaging 13.12 FPS with 98.72% GPU busy time, 11.07 FPS over the slowest 30 seconds, 929 MiB minimum VRAM headroom and 13,238.6 MiB peak process working set. Keep this as diagnostic evidence only. All 7,014 missing camera events were absent lookups, and all 17,535 refused buffer views were UAVs. Neither observation proves a visual cause.

Test 2 now explicitly requests 1920×1080 for Control, Throughput, Room, Atlas and Trace. FullHD remains a compatibility alias. The report excludes rejected resolution overrides even if the fallback happens to match the expected size. Repeat Control and Throughput over the same complete route before comparing.

### Test 2 findings and Test 3 design

December 22, 2026. RX 5500 XT 8 GB, 32 GB system RAM. Each driving result below uses the completed manual five-minute segment. The 268-second Control capture was excluded. The automatic opening interval includes loading. The maintainer started OBS after the measured drive. Visual clips are separate evidence.

| Test 2 drive | Output | Mean FPS | Worst 30 s FPS | P95 frame time | Peak local VRAM | Minimum budget margin | Peak process working set |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control · 133d21 | 1920×1080 | 12.80 | 11.27 | 97.72 ms | 6,200 MiB | 968 MiB | 12.65 GiB |
| Throughput · b29259 | 1920×1080 | 12.99 | 11.27 | 97.31 ms | 6,245 MiB | 864 MiB | 12.96 GiB |
| Throughput with GPU timing · 9325e9 | 1920×1080 | 12.87 | 11.13 | 97.50 ms | 6,231 MiB | 871 MiB | Summary absent |
| Reference · d4f3a8 | 1664×936 | 13.98 | 12.17 | 90.61 ms | 6,066 MiB | 1,033 MiB | 12.73 GiB |

The maintainer reported clearer geometry and much less corruption. Throughput reused about 551 graphics bindings per frame and recorded zero exact cross-pipeline compute reuses. The 0.19 FPS difference from Control on one drive and unchanged sustained low leave the speed gain uncertain. Keep Throughput for its visual result. The lower output still showed focus corruption. Test 3 keeps 1080p, with the same 1280×720 FSR input observed at 1080p in Test 2.

**Where the frame time went.** The profiled drive had 57 complete GPU intervals covering 3,811 frames inside the manual window. Frame-weighted graphics queue time was 77.64 ms. Mesh accounted for 30.33 ms, with 13.86 raster, 13.18 compute, 2.16 compact and 1.13 preparation. Other compute took 29.90 ms, including 3.80 ms on 39f0e9aeb156a61c and 3.45 ms on 22f4971293b8fdcc. The ambient layers accounted for 0.85 ms. Exclude parallel compute and nested wait breakdowns from graphics totals.

The fastest and slowest sets of 14 intervals averaged 69.93 and 87.61 ms respectively. Mesh grew from 24.41 to 38.92 ms, about 82% of the difference. This is an association over one drive. The full 30 FPS budget is 33.33 ms, so improving mesh alone cannot close the measured gap.

| Evidence | Test 3 response |
| --- | --- |
| Geometry improved at 1080p, with no decisive speed gain | Anchor keeps Throughput. Batch tests unused ring slots, compatible compute binding deltas, ordered index validation and bounded indirect dispatch splitting. GPU profiling attributes mesh work to individual pipelines. |
| Room darkened the wall on the indoor pan. Camera reads were absent about twice per frame. | Steady resets on discontinuities and responds to brightness changes in both directions. Separate counters distinguish missing reader, empty sample, recovered sample and rejected projection. |
| Atlas counted 28,077 depth boundaries, including possible empty flushes | Cascade runs that boundary treatment over Throughput and measures actual emitted flushes separately. Test against Anchor at the same camera position. |
| The aim trace ended before both focus markers. Blocks remained at 1080p. | Inspect and Surface use rolling pre-event history. Only Surface separates eligible output-sized color textures. Always check hit counts before crediting a visual change. |

See the [Test 3 run guide and upstream review](../dev/test3/README.md). All Test 3 performance, memory and image-quality outcomes await hardware captures.

The [Test 3 native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51211137806) at [aa312f34](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/aa312f34e3f206e93150ff5052988bf99377ef3e) verified the original source tree and 1,559 candidate files. Windows test summaries recorded 3,421 passes, zero failures and 79 ignored tests. [Windows fixtures and shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51211852913) passed. The [pinned archive and executable](../dev/test3/build.json) are prerelease test inputs. No published release files changed.

### December 22, 2026 — Test 3 Anchor and pre-redesign measurements

The second Anchor session used the familiar checkpoint with OBS closed for Manual01. It recorded 3,771 present intervals over 299.83 seconds at 1920×1080 output and 1280×720 internal resolution. Mean 12.57 FPS, worst 30 seconds 11.53 FPS, slowest 1% 8.62 FPS, GPU busy 98.66%, peak local memory 6,248 MiB, minimum margin 751 MiB and peak working set 12.72 GiB. Later gameplay included recording and different scene loads. Keep its measurements separate.

The checkpoint logged 24,024,726 mesh items in 3,259,490 batches, averaging 7.37 items with 16 slots reported by the active ring. The original 3,068,059 conflicts include unavoidable capacity flushes. Treating every conflict as removable overstates potential savings.

The [profiling patch](../dev/test3/diagnostics.patch) separates ring capacity, batch limits, spare slots, mesh dispatch paths, submission failures and GPU timing loss. The clean Test 3 executable stays pinned for ordinary drives. The [measurement guide](../dev/test3/README.md#what-to-capture-before-the-renderer-redesign) covers the separate instrumented build, marker controls and when to repeat captures.

Decide the next runtime changes from matched evidence.

1. Compare clean Anchor and Batch across the same drive. Check pacing, working set, local budget, geometry and skipped draws alongside average FPS.
2. Profile both configurations. If more items fit per batch without improving GPU time, investigate the expensive mesh shaders, raster work and non-mesh compute programs before increasing ring allocations.
3. Correlate missing geometry with failed submissions, bounds, resource binding and index fallback counters. Inspect video at a matched camera angle. Preserve draw order and keep capacity safeguards until real indirect counts and geometry output can be verified.
4. Repeat a mission after the targeted trials to cover camera cuts, indoor transitions, combat, traffic and streaming. Treat recorded missions as visual evidence and keep them separate from the clean driving comparison.

The [Windows profiling build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51229739045) passed 3,422 native tests with 79 ignored. The new pressure test distinguishes full rings from conflicts with spare slots. Hardware measurements are still pending.

## Test 4

The Test 3 Anchor manual drive averaged 12.57 FPS with an 11.53 FPS worst sustained 30 seconds, 98.66% GPU busy, 6,248 MiB peak local usage, 751 MiB minimum local margin and 12.72 GiB peak working set. The 24,024,726 mesh items across 3,259,490 batches averaged 7.37 items per batch. The 3,068,059 slot conflicts include hard capacity limits. Only conflicts with spare slots are candidates for remapping. No paired Test 3 Batch capture was available to establish a gain.

The two available Anchor startup checkpoints differed substantially. One recorded 3,085 translation misses and 58,346 pipeline creations without a driver blob. The other reported 7,906 translation misses, 939 creations without a blob, 11,684 quad-mask pipeline variants and zero queued creations lacking a stored shader. These counts describe different operations and can overlap. Neither establishes 24,000 absent shader files.

The old prepare command used the translation-only default and omitted the gameplay console selection. All prerelease test runners now pass the selected console and request full preparation. Each generation supports -PreloadAll with sequential progress. Test 4 also prepares eligible pixel quad-mask translations and maintains per-build, per-trial hash lists for variants encountered during play. It preserves driver policy, unsupported hardware exclusions and crash deferrals. Some actual pipeline combinations still require a gameplay launch.

[Replay and Fusion](../dev/test4/README.md) compare one instrumented build. Both retain the earlier RAM limits, 1080p output and triangle order. Both guard zero layouts and clamp the triangle count before multiplying. Fusion combines the Batch, Steady and Cascade paths. It specializes non-power-of-two mesh layouts of 96, 126, 192 and 252 primitives with a general fallback. It reuses unchanged graphics arguments only across compatible roots and stage layouts, rejects overlapping parameters and rebinds mesh output. The new probes track argument writes saved, layout rejections, transitions, UAV barriers, descriptor range and heap errors, shader variants, store failures and cache use. A request past the descriptor limit is a reason to inspect nearby events and footage.

For Test 5, compare the paired drives by GPU phase, sustained frame times, dropped work, RAM and VRAM. Separate startup costs from measured gameplay. Use the measured distribution of primitive limits before expanding specialized code. Inspect binding traces around visual regressions before changing descriptor mapping. A bundled comparison cannot identify the effect of one individual optimization. Repeat the affected path in isolation before promoting a change. Paired hardware results follow below.

The [Test 4 Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51233703616) passed 3,425 native tests with 79 ignored. The build verifies 1,559 source files before applying the Patrick patches. Staging checks the archive digest, executable and patch chain.

### Test 4 paired driving results

Both manual windows covered five minutes without OBS at 1920×1080 output and 1280×720 FSR input. Raw PresentMon intervals agreed with native presents. GPU profiling was active. The drives were separate gameplay sessions, so repeat the route before attributing a change to one optimization.

| Manual driving metric | Replay | Fusion |
|---|---:|---:|
| Rendered FPS | 12.36 | 13.88 |
| Worst sustained 30 seconds, FPS | 10.93 | 12.20 |
| 1% low FPS | 8.44 | 9.24 |
| Frames above 100 ms | 271 | 23 |
| Mesh stage total, ms per frame | 33.89 | 25.46 |
| Non-mesh compute, ms per frame | 29.93 | 29.84 |
| Occupied batch slots | 45.61% | 93.43% |
| Peak local memory, MiB | 6,270 | 6,334 |
| Minimum budget headroom, MiB | 732 | 683 |
| Peak process working set, MiB | 13,849 | 13,803 |
| Missing mesh pipeline events | 207 | 217 |

The missing pipeline counts triggered review in both runs. Mesh timings are directional. Both runs reported 3,085 successful startup shader misses. Across the full sessions the two request lists contained 14,201 unique container and variant pairs, with 14,138 shared. Counts include failed attempts. The Fusion recording showed rectangular yellow and white artifacts during aiming around 2 minutes 20 seconds and 2 minutes 24 seconds. The exact faulty pass remains unconfirmed.

## Test 5

[Testing guide](../dev/test5/README.md) · [Native changes](../dev/test5/runtime.patch)

Fusion needs about 22 ms less frame time to reach the 50 ms budget for 20 FPS. Keep 1080p output, FSR input, triangle order, full shadow mesh submission and the existing memory policy. Measure a matched driving route before making release decisions.

- Foundation carries Fusion rendering settings. All profiles separate absent host pipelines from pipelines lacking emulation and record direct dispatch counts, dimensions and workload for five heavy compute shaders. Individual pipeline timings and marker traces remain available.
- Compute extends the existing screen-probe pure-expression reuse pass to four more measured shader hashes. The original 39f0 pass remains active. All five hashes use the registered BalancedRemat profile, which can shorten the time temporary values occupy registers by recomputing selected expressions. The first Windows test run caught an unregistered switch. Routing selection through the existing per-shader registry keeps the cache audit intact. The new targets use source-based translation keys. This experiment preserves dispatch sizes and does not skip passes.
- Combined adds group-shared finite-position validation on eligible 128- and 256-primitive layouts with up to 128 vertices. It retains the scalar path for other layouts and falls back to Fusion if shader compilation fails. A quad-mask variant lacking mesh emulation can use the valid original pipeline. Check edges for coverage changes.
- Combined also isolates eligible aliased 1080p color targets with a 32 MiB admission budget and disables recognized vignette and dark-edge gradients during translation. The budget bounds candidate sizes rather than allocator overhead. This workaround changes scene-wide edge effects. Test normal aim, focus, release and camera motion before considering any of these changes permanent.
- Preload merges only identifiers across profiles of one build and accepts two known Test 4 request streams from local ZIPs. It tries observed fallback variants even when base translation fails. New histories record successful translations. Each cache retains startup counters for same-profile comparisons. Existing offline driver checks and crash exclusions stay active.

The three-profile design isolates the added compute pass. Combined bundles several changes, so a visual improvement there needs a follow-up comparison before its cause can be assigned. The first driving results follow below.

The [Windows renderer run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51249398116) passed the native suite, including the shader registration check and shared index shader compilation. The [build manifest](../dev/test5/build.json) pins the archive and executable digests.

### Test 5 driving results

Each row uses one five-minute manual drive with OBS closed on the RX 5500 XT. A separate Combined recording averaged 13.97 FPS. Route and traffic differences limit comparisons.

| Profile | Mean FPS | 1% low | Slowest 30 s | Frames over 100 ms | Peak local MiB | Minimum headroom MiB | Missing host events |
|---|---:|---:|---:|---:|---:|---:|---:|
| Foundation | 14.02 | 9.89 | 12.57 | 17 | 6177 | 759 | 178 |
| Compute | 14.11 | 9.12 | 12.30 | 38 | 6327 | 617 | 143 |
| Combined | 14.37 | 10.23 | 12.53 | 6 | 6249 | 677 | 110 |

All 431 missing pipeline events occurred before mesh emulation selection. No quad fallback occurred in those drives. GPU times were flagged for review. Combined spent about 25.15 ms per frame on mesh work and 27.92 ms on compute. The 22f4 pass fell from about 3.45 ms in Foundation to 2.57 ms in Combined. The focus clip showed activation and release without the previous rectangular corruption. The responsible change remains uncertain.

All three logs showed pipeline cache entries increasing from 60,627 to 83,495 during world loading. Each reported 3,085 startup shader misses and 13,247 cumulative misses through render-phase preparation. Combined waited about 88.95 seconds at the render-phase barrier. These counts measure different work. The 22,868 entry increase alone does not establish that many shaders need translation.

## Test 6

[Testing guide](../dev/test6/README.md) · [Renderer changes](../dev/test6/runtime.patch)

The 20 FPS target allows 50 ms per frame. Test 5 Combined took about 69.6 ms on average. All profiles inherit Combined's 1080p FSR output and focus workaround. The workaround still suppresses recognized edge effects globally. The new counters classify failed direct mesh lookups, identify depth-only work, measure recovery costs and sample up to 128 distinct pipeline and reason pairs in the runtime log.

- **Continuity** keeps Combined's rendering behavior with the new instrumentation and preload.
- **Geometry** hints eligible mesh work at bind time, then checks for late publication after a missed lookup. One worker already building a pipeline may receive a 200 microsecond polling window per frame across all threads. The driver safeguard stays active. No substitute geometry is drawn.
- **Performance** adds specialized index math for 128 and 256 primitive layouts, register-based position validation and reuse of repeated vertex loads. It also tests arithmetic reuse and balanced rematerialization on 8bbcbda6008eaa37, 2dc364df5d3278b8 and 191ecaed66eea3b1. Compare individual pipeline costs before attributing a gain to one change.

The three Test 5 request inventories contain 13,493 unique shader and variant pairs. Test 6 imports those identifiers from matching local reports, scans the installed files and attempts packed depth translation for eligible observed meshes. Logs track scan coverage, offline skips, startup misses, later translations and world wait time. A warm repeat measures persistence.

The [Windows Test 6 run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51266271509) passed 3,430 native tests with 79 ignored and zero failures. The [candidate manifest](../dev/test6/build.json) pins the executable, build commit and archive. The [shader check](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51266271670) compiled the new scalar path with the Windows SDK.

## Test 7

### What Test 6 measured

The three five-minute driving captures on the RX 5500 XT used 1280×720 internal rendering and 1920×1080 output. Figures include diagnostic overhead. The slowest 1% uses elapsed time for the slowest frames. Minimum headroom uses the changing Windows local budget.

| Test 6 profile | Average FPS | 1% low FPS | Worst 30 s FPS | Minimum spare MiB | World wait s |
|---|---:|---:|---:|---:|---:|
| Continuity | 14.04 | 9.71 | 12.17 | 688 | 30.95 |
| Geometry | 14.34 | 9.73 | 12.50 | 643 | 33.33 |
| Performance | 14.04 | 10.00 | 12.67 | 717 | 31.07 |

Test 5 Combined measured 14.37 FPS on one drive and 13.97 on another. The Test 6 spread fits inside that range. GPU busy was roughly 99%. World preparation fell from about 89 seconds in the Combined capture to 31–33 seconds. All three Test 6 runs showed zero shader misses through world preparation. Shader translation and driver pipeline readiness are separate.

The Test 6 reports showed 340 pending mesh misses across the drives, 268 in the request queue and 72 building. No late recovery or terminal failures were recorded. Performance averaged 14.91 items per 16-slot batch, about 353 full-ring conflicts and 1,832 compact capacity fallbacks per frame. Indirect record clipping was zero. These counters identify pressure points. They cannot estimate saved milliseconds or establish the cause of a visible defect. Treat individual GPU costs as directional where timing checks flagged overlap.

### Native 1080p experiment

Native resolution raises the pixel count by 2.25×. Reaching 20 FPS requires reducing approximately 70 ms per frame to 50 ms despite that increase. Reaching 30 FPS requires 33.3 ms. No frame generation or reduced internal resolution counts toward either result. Test 7 has three [profiles and a common route](../dev/test7/README.md).

- **NativeControl** moves Continuity to a 1/1 internal scale with the title's own AA. All profiles retain Combined's edge suppression for focus, the texture reduction and the Test 6 offline depth and variant preload. Six verified inventories contain 13,504 distinct shader and variant pairs, 11 more than the three Test 5 inputs alone.
- **Patrick Mesh** replaces the ordered index expansion shader, sharing position checks across 128 lanes for eligible 128/256 primitive layouts. Irregular layouts use scalar checks. The kernel keeps triangle order and sentinel zero and rejects invalid references and nonfinite positions. Shader creation can fall back to the earlier shared path. Demand at bind time promotes eligible work and checks for published pipelines without the timed spin. Keeping base pipelines has an 8 GiB free system memory guard.
- **Patrick Mesh scratch allocation** tests up to 24 independent slots with 6 MiB plus a 64 KiB allowance for each index buffer. Eligible pools must fit 5% of the current local budget and leave 2 GiB at allocation time. Smaller choices and the legacy allocator remain available. Scratch can rise from 162 to 340.5 MiB. Check slot counts and minimum headroom during driving before keeping this change.
- **Patrick Render** includes Patrick Mesh. It flushes rectangular depth atlas regions on viewport or scissor changes, uses a stable four-tap ambient gather with depth rejection and guards against invalid samples. It tests fast resolve and coherent gathering, and tunes compute shaders 39f0e9aeb156a61c and 22f4971293b8fdcc. The streaming controller aims for a quarter of local budget bounded to 1–2 GiB, with a 1 GiB reserve cap. This cannot guarantee spare memory. Check for texture pop-in, missing contact shadows and unstable highlights.
- **Telemetry** records dispatch shapes and bounded first observations of mesh pipeline events by capture and key. The segment ID refreshes once per sample, so the first second can be incomplete. A missing phase can fall outside the capture or sampling limit. Ready at use is a lookup observation, not proof of a visible draw. Check the workload counters alongside the timeline. Mixed render sizes exclude a run. Clean repeats must pass coverage, pacing and memory gates before visual review.

Patrick Mesh and Patrick Render name Patrick's changes within the existing VODKA NoMesh / Vodka Legacy runtime. The D3D12 backend, translator and upstream credits remain. The design review included [Vodka Legacy](https://github.com/cgz12345/vodka-legacy), [LumeGX RDNA1](https://github.com/gabztoo/LumeGX-RDNA1) and [Larp Navi Aishi](https://github.com/aishiteruwu/Larp-Navi-Aishi). The experiment keeps writable scratch independent and avoids changing the root constant layout. It does not import those forks wholesale.

### Verification

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51293393271) recorded 3,433 native tests passed, zero failed and 79 ignored. The [Windows harness](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51294685209) checked shader compilation, synthetic captures, missing memory samples, mixed resolution and a slow ten-second window. The [manifest](../dev/test7/build.json) identifies the runtime. These checks cannot establish RX 5500 XT performance or image quality.

Earlier recordings show bright horizontal blocks while aiming. The later focus samples look clear. Recheck focus transitions and inspect guardrails, road signs, bridge shadows and foreground lighting while rotating the camera. Footage was sampled, and the captures do not include a matched Xbox reference.

### Test 7 native startup revision

Two NativeControl launches failed at the same title offset (0xbfb84c) with a 0xc0000005 read at 0xc. Both logged 1280×720 before 1920×1080 and neither produced a scored drive. The first exception was logged before the 1080p message. This sequence alone cannot establish the cause.

StartupCheck loaded the save with 1280×720 internal rendering and 1920×1080 output. FSR was requested but unavailable, so the title used its own scaling path. The partial 461-second capture included loading and reached 6,177 MiB local usage with 685 MiB minimum headroom. It is excluded from native driving comparisons.

The [startup revision](../dev/test7/startup.patch) selects a fixed 1/1 ratio for both size queries on explicit Test 7 native launches at 1920×1080. It avoids requesting an extra frame reset solely to apply that same scale. StartupCheck retains the old settings path. Existing profile caches and the Test 7 shader code are unchanged. The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51305972564) requires a new hardware check. Inspect FirstQueryPin, FirstInternal and the reported size history before comparing gameplay.

### Test 7 native results

All three later sessions reported the first-query pin and 1920×1080 internal and output sizes. The first two had manual drives with GPU profiling and review flags. No clean release score was established.

| RX 5500 XT 8 GB | Manual average | Slowest 1% FPS | Worst 30 s | Min local headroom | Mesh pipeline misses |
|---|---:|---:|---:|---:|---:|
| NativeControl | 11.17 | 8.50 | 10.23 | +96 MiB | 35 |
| PatrickMesh | 10.05 | 6.76 | 9.17 | −1,858 MiB | 1 |

PatrickMesh reduced compact capacity fallbacks from about 2,124 per frame to zero. Total measured mesh work including raster was still 28.26 ms against 27.97 ms for NativeControl. The monitored budget was exceeded throughout the PatrickMesh drive. Both drives had over 98% reported GPU busy time. Treat these as leads because the route and GPU timing checks were imperfect.

PatrickRender was the preferred visual reference. The capture ended after about 332 seconds and contained no manual drive. The last 70 seconds ran at roughly 5.5 FPS and the worst opening margin was −1,491 MiB. In the last ten GPU intervals, compute averaged about 121 ms per frame, including about 67 ms for ScreenProbes ActivateRays (39f0). The corresponding pass averaged 7.30 and 7.42 ms on the two manual drives. Scene, memory pressure and compiler policy all differed. Avoid assigning the entire regression to any single change.

PatrickRender's preload reported 25,758 of 26,766 shaders prepared and 1,008 skipped. It checked 16,992 pipelines and reported 8,765 unsupported mesh pipeline checks. The imported history only requested 11 variants. These categories describe different work and cannot be added together. The Test 8 local scan makes variant selection independent of a Desktop archive.

## Test 8

December 23, 2026 · [Instructions](../dev/test8/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51319442756) · [Candidate identity](../dev/test8/build.json)

The next milestones are 66.67 ms per rendered frame for 15 FPS and 50 ms for 20 FPS, with a minimum 1,024 MiB margin below the current DXGI local budget. The first two Test 7 profiles averaged about 90 and 100 ms. Recovering the large lighting-pass regression alone would still leave a substantial gap.

- **Patrick Mesh** issues the packed triangle read before the position barrier, shares validated one-based vertex identifiers across a tile and preserves all-corner rejection. It retains the expanded index capacity. The preferred 16-slot scratch layout saves 113.5 MiB relative to the previous 24-slot layout. Check ring pressure and fallback counts before deciding whether the trade pays off.
- **Patrick Render** inherits the first-query scale, focus workaround, shadow handling and coherent ambient resolve. Revert the wide compiler settings on 39f0 and 22f4. PatrickTune varies only 39f0 against PatrickCore. Confirm lighting from the same camera angles.
- **Memory** removes blanket base graphics pipeline retention. PatrickCore and PatrickTune allow selected unseen shadow pipelines when the cached local budget reading leaves at least 2 GiB and the existing system checks pass. PatrickLean skips that speculative retention. The streaming policy seeks more reserve under pressure. Published graphics pipeline objects remain valid. This does not guarantee headroom.
- **Shader preparation** starts each preload in a new profile directory. A cold scan derives variant requests from the local game. Same-profile textual identifiers can extend those requests. The runtime can still encounter state-dependent combinations at play time. Measure actual misses separately from the increase in driver pipeline counts.
- **Measurement** adds 33 cumulative counters and four native fields covering pipeline work and first use, dispatches, geometry, pressure and residency. Keep manual segments distinct from the automatic startup capture. Examine timing coverage, budget minima, pressure events and missed draws before attributing changes to the compiler. Confirm any gain in a matched clean repeat.

The Windows native suite recorded 3,438 passed, zero failed and 79 ignored. Hardware performance, artifact-free rendering, focus behavior and actual shader coverage on the game files remain to be verified.

All nine [Windows harness jobs](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51321438035) passed after correcting a PowerShell 5.1 sampler parsing error. They exercised shader compilation, launcher and worker builds, staged runtime verification, the PresentMon download, three-profile queue, isolated save copies, fresh shader directories and synthetic time alignment. The launch fixture uses a mock game boundary. It cannot confirm driver behavior or the optional Windows counter providers on the target PC.

### Test 8 results

RX 5500 XT 8 GB, native 1920×1080. One profiled, five-minute manual drive per setting on December 23, 2026. OBS was closed for the measured drives. These exclude automatic startup. The separate recording helped check vegetation, traffic, water and bridge views. It does not contribute frames to the table.

| Profile | Average FPS | 1% low FPS | Slowest 30 s FPS | Minimum local margin, MiB | Peak working set, MiB | Compute, ms | Mesh, ms | Pending mesh events |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| PatrickCore | 11.03 | 8.52 | 10.23 | +77 | 13,656 | 40.23 | 28.20 | 135 |
| PatrickLean | 11.12 | 7.89 | 10.03 | +138 | 13,167 | 40.25 | 27.39 | 130 |
| PatrickTune | 11.15 | 7.91 | 10.20 | −150 | 13,600 | 40.13 | 26.98 | 290 |

None of the 90 complete ten-second windows reached 15 FPS. None held a 1,024 MiB margin throughout. Tune exceeded the local budget. A 0.12 FPS spread across different drives is too small to pick a speed winner. Keep Core's rendering settings. At about 90 ms per frame we need to recover roughly 23–24 ms for 15 FPS and 40 ms for 20 FPS.

- GPU busy averaged close to 99%. In the slowest third of windows, combined mesh compute, indexing and raster timing rose about 7–9 ms over the fastest third. General compute changed by about 0.6–1.9 ms. CPU mesh recording rose from roughly 29–33 ms to 42–43 ms per present. CPU time overlaps GPU work and some timings nest inside others.
- The 39f0 lighting program measured 7.22–7.30 ms. Three other programs, 8bbc, df11 and 2dc3, took about 2.7, 1.5 and 1.3 ms. Two had no direct calls in the counters. Track indirect work before interpreting those zeroes.
- The shader scan reported 25,758 of 26,766 prepared, 1,008 skips, 1,013 variant failures and no driver failures. No shader misses were reported in the startup, world or manual windows. Lean still recorded 38 manual shader errors. Check failures and pipeline readiness separately. Of 103 distinct pending mesh identifiers, 58 recurred on at least two drives, including 31 across all three. These are potential visual gaps. Their timing does not explain the sustained slowdown.
- The reserve frequently reached its 1,024 MiB ceiling. That ceiling controls streaming admission. It does not guarantee a corresponding amount of free VRAM.

Across 169 complete GPU intervals, comparing the most and least expensive thirds separately per drive, the largest recurring increases included 39f0 (+0.68–0.77 ms), mesh compute ff2a (+0.39–0.49 ms) and mesh raster 0a2e (+0.37–0.43 ms). The three Boost targets together cost about 5.5 ms on average. Compaction and ambient resolve together accounted for about another 4.7–4.8 ms. Even eliminating these costs entirely would leave a substantial gap. GPU timing coverage was 97.15–99.13%, with zero lost marks. All three timing reports request review due to mesh submission warnings.

## Test 9

[Windows guide](../dev/test9/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51343937289) · [Build identity](../dev/test9/build.json)

All three profiles retain the native scale, focus workaround, lighting, shadows and scratch capacity. Test 9 hardware results are pending.

- **Patrick Mesh** uses a bounded CPU index count for eligible ordered direct draws, avoiding indirect draw execution when the exact count is already known. PatrickTile tests one 128-thread group for both halves of an eligible 256-face meshlet. The two halves share vertex validation. Check paired coverage, triangle order, clipping and fallback behavior.
- **Patrick Render** shares a 10×10 patch of reconstructed positions for an 8×8 tile, including the border. This reduces 320 source-level position evaluations to 100 on a full tile. It keeps the ambient occlusion samples and four probe taps, discards invalid neighbors individually and retains the earlier resolve if compilation fails. PatrickBoost changes compiler policy for 8bbc, df11 and 2dc3 only, relative to PatrickFlow.
- **Patrick Pipeline** adds 58 route identities to the local history used for priority decisions. The runtime still has to find or create each matching state. No driver binaries are imported. The memory controller can withhold up to the smaller of a quarter of the current budget and 1,664 MiB from streaming. Watch texture arrival, residency churn and hitches as well as the minimum margin.
- **Diagnostics** track direct draw avoidance, paired dispatch coverage, pipeline demand, queue depth, indirect work and reserve changes. Compare CPU phase deltas and GPU timing in the same windows, then repeat the most promising drive without detailed profiling. The console uses one padded progress row while the worker logs separately.

The Windows x64 native build passed 3,443 tests with zero failures and 79 ignored. The [candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51343937289) is pinned by source commit, archive SHA-256 and executable SHA-256. GitHub lists January 22, 2027 as the artifact expiration date. Separate CPU reference comparisons covered 625,664 face outputs, 100,000 bounded draw counts and 320 tile coordinate accesses. These checks do not validate the AMD driver, actual image quality or sustained frame rates.

All ten [Windows harness jobs](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51345432919) passed on the pinned build. Coverage includes shader compilation, the launcher and worker, PowerShell 5.1 fixtures, the verified archive, profile order, save isolation, separate shader directories, report calculations and the progress row width. The runner used a simulated game boundary. Confirm progress display and gameplay on the target machine.

### Test 9 results

December 23, 2026. RX 5500 XT 8 GB. Native 1920×1080 manual driving, one profiled run per setting. The first 180 seconds of each manual segment provide a comparison for Test 10. To reconstruct the shorter segments, use the QPC start marker and frequency, omit the boundary-crossing first interval and divide the frame count by summed frame durations. Automatic startup is excluded.

| Run | 5 min FPS | 3 min FPS | 3 min mean ms | 3 min peak ms | 3 min intervals ≤60 ms | 5 min min margin MiB | 5 min mesh ms | 5 min compute ms | 5 min mesh misses |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Flow | 11.19 | 11.62 | 86.09 | 130.28 | 3 / 2,090 | 7 | 26.74 | 40.15 | 56 |
| Tile | 11.25 | 11.62 | 86.08 | 114.59 | 16 / 2,090 | 48 | 26.39 | 40.14 | 43 |
| Boost | 10.98 | 11.35 | 88.08 | 144.75 | 0 / 2,043 | 11 | 27.28 | 40.95 | 21 |

GPU busy measured 98.75–98.98%. Timing reports flag mesh submission failures for review. All three drives reported zero manual shader misses and zero manual shader errors. Startup still reported errors and skipped variants. One run per profile cannot establish causal gains. No full ten-second interval in the manual drives held 15 FPS. The 1 GiB headroom counter recorded zero qualifying ticks during the measured manual windows.

- About 6,008–6,102 ordered 128-face submissions per present and zero 256-face submissions explain why the paired kernel had no coverage. Avoid inferring a Tile advantage. Flow's visible settings and direct draw optimization remain the basis for the unified build.
- CPU batch recording rose from about 27–31 ms per present to 43–46 ms in the slowest third. Heap selection rose from roughly 9 ms to 12–14 ms. CPU times overlap GPU work. Raster and mesh compute each slowed substantially. General compute is the largest sustained cost. The 2dc3 indirect gather used six host submissions per call.
- The Test 9 priority checks saw 50–55 ready and no cold checks per run among the original 58 hints. The checked subset varies by drive. Forty additional pipeline keys appeared in pending states during the manual segments. Repeated startup demand adds 194 other keys. These identifiers guide admission and scheduling only.

## Test 10

[Guide](../dev/test10/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51364568546) · [Verified artifact identity](../dev/test10/build.json)

Patrick Unified combines changes in one native 1080p profile. Measure the maximum interval between presents, mean, P99, number above 60 ms and fraction at or below 60 ms. Keep the 480-second automatic capture separate. Manual segments now last 180 seconds. Averages alone cannot qualify a run. A clean qualification additionally requires measured memory coverage, 18 full windows, valid first-query resolution, complete recorder status and an adequate local budget margin. Hardware performance is pending.

| Area | Implementation | Next evidence |
|---|---|---|
| Patrick Mesh | One group per eligible 128-face meshlet, masked shared reads, bounded index stores and reduced argument traffic. Reuse unchanged auxiliary bindings only with matching root and stage bindings. | Check actual path coverage, output volume, ring pressure, CPU recording and edge geometry. |
| Patrick Render | Skip unnecessary resolve work if lighting is unavailable or the reconstructed center is invalid. Unroll four taps and skip history reads beyond the depth cutoff. Keep the shadow atlas, focus workaround and AO samples. | Inspect lighting and reflections while rotating the camera. Check depth rejection and overdraw in a separate GPU capture. |
| Patrick Compute | Allow the validated 1080/1088 padded texture pair only for a matching 120×68 grid and exact gather list extent. Track validation and fallback. Cache repeated shape observations per recording thread. | Compare 2dc3 submissions and time. Review 39f0, 8bbc and df11 for occupancy, register pressure and stalls. |
| Patrick Pipeline | 292 known state identities. Move these ahead of ordinary drawn preload work. Keep live demand ahead of preload and respect memory checks. | Compare promotions, ready checks, misses, errors and startup latency. |
| Memory and scheduling | Hold the existing adaptive reserve during low-margin recovery. Preserve scratch limits and resource barriers. Add CPU, transfer, pressure and barrier context to peak windows. | Use memory traces for allocation lifetimes and bandwidth. Investigate heap selection, batching and queue overlap. |

Reusing geometry across frames, culling additional objects, fusing passes and moving GPU work to parallel queues remain investigations. The logs do not establish resource immutability, visibility, ordering or safe synchronization for these changes. The optional AMD tools workflow keeps external driver captures separate. No claims about actual wave occupancy, register spills, cache hit rates or bandwidth come from PresentMon.

The native suite recorded 3,447 passes, zero failures and 79 ignored tests. Separate CPU reference comparisons covered 327,680 faces, including out-of-range indices and invalid positions. The candidate is pinned to c9450bb2ec61 with separate archive and executable digests. The Actions artifact is scheduled to expire January 22, 2027.

All 11 [Windows checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51366853878) passed. Staging verified the pinned package and PresentMon 2.6.0, selected PatrickUnified as profile 1 of 1 and used isolated storage. The synthetic recording test checked automatic and manual boundaries, cancellation and rejection of one 70 ms frame in a three-minute sample. These checks use a simulated game boundary. Actual driver performance, lighting and geometry still require an RX 5500 XT drive.

## Test 10 results

The native 1920×1080 Patrick Unified manual drive on December 23, 2026 recorded 2,054 intervals in three minutes. The diagnostic capture averaged **87.6015 ms (11.42 FPS)** with 108.10 ms P99, a 145.0935 ms peak and 2 intervals at or below 60 ms. The slowest 30 seconds averaged 10.67 FPS. GPU busy averaged 99.1%. Minimum local budget headroom was 497 MiB. The first three minutes of Test 9 Flow averaged 86.09 ms. Different scenes, traffic and tool overhead limit the comparison.

GPU results require review. Main queue timing was about 87.45 ms, compute 40.36 ms and combined mesh stages 24.66 ms, including 12.70 ms raster, 8.74 ms mesh compute, 2.64 ms compact and 0.57 ms preparation. Timings can overlap. Across 18 windows, mesh compute varied from 5.51 to 11.79 ms. The 16-slot pool hit roughly 338 full-ring conflicts per present. Four color mesh pipeline misses affected 37 groups. The manual interval recorded zero shader misses or clipped indirect records. The truncated last native row invalidated session totals in the original report. The last intact row showed 254 ready checks and two cold checks.

## Test 11 candidate

[Guide](../dev/test11/README.md) · [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51375101531)

The [Vodka Legacy v0.8.11 notes](https://github.com/cgz12345/vodka-legacy/commit/4ea86be0286022ec0e94050defc0d7f1314b88f1) motivated a local adaptation of shared mesh storage. Patrick groups four disjoint output and compact index slices per resource, tracks barriers by resource and preserves individual dispatch arguments, maps and per-draw limits. A 20-slot attempt uses about 57 MiB more scratch than the full 16-slot layout. It must fit the existing allocation limits. Smaller and unshared layouts remain available if allocation fails. The descriptor pass advances through sorted writes with a lower-bound restart for out-of-order runs. New counters record physical arena counts, merged transitions and descriptor demand.

The new Windows candidate includes a separate AMD ADLX sensor process. An optional, independently installed AMD CLI can trigger a driver trace. Reports separate 60 ms mean performance, tail latency and 1 GiB memory margin. This is a prerelease experiment. Hardware verification must check barrier cost, pressure, visibility, shadows, focus and driving performance.

## Test 11 results

Three 180-second manual runs at native 1920×1080 on the RX 5500 XT. The clean run had the lowest mean but still had ten missing mesh PSO events, so it is provisional.

| Run | Mean ms | FPS | P99 ms | Minimum margin MiB | Mesh misses |
|---|---:|---:|---:|---:|---:|
| Diagnostic | 86.50 | 11.56 | 111.86 | 374 | 3 |
| Clean | 85.62 | 11.68 | 107.42 | 397 | 10 |
| AMD Profile | 87.67 | 11.41 | 115.23 | 307 | 0 |

The diagnostic run used 20 slots and reported 270.83 ring conflicts per present, down from 337.76. Mesh measured 23.51 ms and general compute 40.35 ms. GPU timing was marked for review in this pass. The trace run measured 24.11 ms mesh and 40.91 ms compute. In both, 39f0 measured about 7.2 ms and increased on slow intervals. Two other expensive programs, 8bbc and 2dc3, used indirect dispatch. Zero direct groups alone would hide this work. All three startup reports logged 1,013 variant failures with no reported driver failures.

The single AMD capture requested at frame 4750 contained 37,870 samples per derived counter. Summed hits divided by summed requests gave 91.87% instruction, 95.55% scalar, 71.44% L0, 16.39% L1 and 68.24% L2 cache hit rates. These numbers describe the captured workload only. They cannot identify a particular shader as the bottleneck.

## Test 12 candidate

[Guide](../dev/test12/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51390648583)

Patrick Mesh packs adjacent 128-face path triangles into 16-bit indices when the direct group count or conservative indirect cap guarantees all possible IDs fit below 65535. Zero remains the invalid vertex. Fused paths and larger or unrecognized layouts retain their existing format. Shared argument slices use distinct offsets and physical resource state tracking. Patrick Render skips four unused corner reconstructions in its ambient tile. The pipeline priority list adds seven observed requests. Diagnostic shape caching grows from 64 to 256 entries with a full shape comparison.

Twelve native counters cover shared arguments, transition reductions, narrow and wide draws, direct payload savings, four named compute workloads, other direct groups and large dispatches. Four direct-group totals provide a cross-check against earlier counters. Reports add program timing sensitivity and a bounded decoder for the observed RDF3 cache counter layout. The AMD Profile ZIP includes the raw trace. Clean, Diagnostic and AMD Profile runs have separate labels. The shader deletion prompt is limited to generation folders under stamped Test 12 Patrick Unified caches.

The target remains a clean 60 ms mean with at least 1,024 MiB of sampled budget margin. The Test 11 clean run requires a further 25.62 ms reduction. Hardware verification is pending.

## Test 12 results

Both available Patrick Unified manual segments cover the same 180-second benchmark at native 1920×1080. The clean session closed before the result archive was generated. The duplicate AMD ZIP represents one capture. No clean Test 12 baseline is available.

| Manual drive | Intervals | Mean | FPS | P99 | Peak | ≥80 ms | ≥100 ms | Minimum local margin |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 2,063 | 87.18 ms | 11.47 | 110.22 ms | 189.37 ms | 1,565 | 218 | 561 MiB |
| AMD Profile | 2,029 | 88.67 ms | 11.28 | 110.18 ms | 465.04 ms | 1,589 | 280 | 431 MiB |

The AMD profiler can perturb pacing. Keep that 465 ms peak in the trace record and compare performance using clean runs. The old mode suffix on the scene name caused the summary to show a zero FPS target. Test 13 stores the mode separately and recognizes those older labels.

**GPU timing.** Diagnostic samples covered 95.64% of the manual interval set and require review. Compute averaged 40.46 ms, including 7.30 ms for ActivateRays (`39f0`). Mesh averaged 24.04 ms, comprising 8.54 compute, 12.28 raster, 2.72 compaction and 0.50 preparation. The AMD run covered 98.62% and reported 41.04 ms compute and 24.82 ms mesh. The slowest third of diagnostic ten-second windows spent 9.36 ms more on the main queue than the fastest third. Mesh compute, raster and compaction together accounted for 5.63 ms of that difference. The 128-face path handled about 5,732 candidate draws per present. About 40% of ordered draws used narrow indices.

**Peak diagnosis.** The worst diagnostic interval ended near 172.14 seconds. At its completion, the native frame recorded 105.83 ms of accumulated submission preparation, with zero reported submission or pipeline wait. The single missing mesh color pipeline occurred earlier, around 144.77 seconds. Across diagnostic intervals at least 100 ms long, median GPU busy time was 93.67 ms and median preparation time was 11.72 ms. Under 80 ms those figures were 80.37 and 2.60 ms. The intervals and worker counters overlap. The finer timers in Test 13 can help separate the causes.

**Cache and preload.** The AMD trace contained 35,768 samples per derived counter. Request-weighted L1 and L2 hit rates were 17.60% and 69.38%. Using 256-sample groups, the L2 window with the most requests had 99.27% hits while the largest miss burst had 33.48% hits. Neither window identifies a specific shader. The local scan prepared 25,758 of 26,766 base containers, skipped 1,008 and reported 1,013 extra variant failures. The manual diagnostic drive showed zero new shader translation errors and zero shader cache misses. The prior logs cannot tell how many failed variants shared failed base containers.

## Test 13 candidate

[Testing guide](../dev/test13/README.md) · [Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51551543779) · [Source patch](../dev/test13/runtime.patch)

- **Patrick Mesh** handles eligible 128-face meshlets with 64 lanes. Each lane fetches two adjacent triangles and validates up to two positions. The shader retains triangle order, index bounds and both 16-bit and 32-bit output formats. Unsupported layouts and failed pipeline creation fall back to the earlier kernel.
- **Compute** skips group prefix scans and synchronization for single-record dispatch clamps. The multi-record path uses direct saturation when the group exceeds the remaining budget. Count masking, dispatch bounds and the six-part gather fallback remain intact. A targeted non-wide compiler policy shortens temporary lifetimes on `39f0` during both preparation and gameplay. The earlier broad compute experiment is disabled.
- **Patrick Render** shares a 3×3 neighborhood of depth and directional light samples within each 8×8 workgroup. It uses the existing camera tile barrier, retains four taps and the ambient occlusion settings, and reads the original buffer for samples outside the shared neighborhood.
- **Diagnostics** add 28 native counters, including six submission preparation phases, settle time, list counts, mesh coverage, lighting initialization, two compute workloads and seven reasons for rejecting the fast gather layout. Shader preparation retains rejection summaries and counts failed variants whose base also failed. Manual results cross-check precise peak thresholds and report frame-level attribution, timing bands and mesh and compute sensitivity. AMD reports separate cache traffic from miss bursts.
- **Workflow** keeps one profile, the 480-second startup capture and 180-second manual drive. Menu option 6 salvages surviving raw logs after an interrupted run. Recovery never generates a score.

The immediate goal is a clean three-minute peak below 100 ms, ideally below 80 ms. Report P99, the number of late frames, the 60 ms mean goal and 1 GiB margin alongside the worst frame. Test 13 has no measured RX 5500 XT result yet.

**Windows build verification.** The native candidate at [99bf0ec5](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/99bf0ec5a06eb81a1ff881f48292ae83e104961f) passed 3,452 tests with zero failures and 79 ignored. This includes the mesh ownership tests, Windows shader compilation and dispatch budget boundary cases. The [manifest](../dev/test13/build.json) pins the archive, runtime and AMD sampler digests. The candidate does not replace the published 1.0.1 launcher.

## Test 13 results

The native 1920×1080 Clean manual drive contained 2,119 submission intervals. Mean time was 84.91 ms (11.78 FPS), P99 was 108.5 ms and the maximum was 179.19 ms at about 111.34 s. There were 138 intervals at or above 100 ms. Display changes gave a different picture, with 20 intervals at or above 100 ms, P99 of 99.74 ms and a maximum of 176.48 ms. Peak local usage was 6,629 MiB with only 459 MiB of minimum budget margin.

Diagnostic mean was 87.23 ms versus 87.18 ms in Test 12. The Test 12 Clean capture was lost, so there is no equivalent clean comparison. GPU busy time approached 99% in the Test 13 clean run. Diagnostic compute averaged about 40.55 ms including 7.23 ms for ActivateRays. Mesh time rose from about 23.91 ms to 36.76 ms in the final window. Preparation overlaps GPU execution. Summing these counters exaggerates frame time.

Color pipeline misses were six in Diagnostic, one in AMD Profile and zero in Clean. Prioritizing missing pipelines can improve startup consistency but cannot explain all the slow frames. The AMD capture spike at frame 4,751 followed the trace trigger at 4,750. Use Clean for comparisons.

## Test 14 candidate

[Windows guide](../dev/test14/README.md) · [Native patch](../dev/test14/runtime.patch) · [Build identity](../dev/test14/build.json)

- **Patrick Compute** specializes the single indirect dispatch clamp and simple one-dimensional work, and tries the sink/rematerialization policy on four additional programs during preparation and play. Final Gather accepts a verified single-slice view and distinguishes absent declarations, unbound flags and rejected views. Unverified layouts keep the full dispatch.
- **Patrick Mesh** assigns four ordered triangles to each of 32 threads on eligible 128-face groups. Both index widths retain invalid-face handling, position checks and primitive ordering. The existing fallback remains available. The smaller group can cost occupancy, so compare measured GPU time and inspect moving vehicles and foliage.
- **Patrick Pipeline** prioritizes 303 route keys, up from 299. Eligible mesh dispatches and draws update the changed range of root constants. Counters track skipped words. Upload staging filters repeated keys and avoids redundant resource queries. Under memory pressure Patrick limits optional local copies by up to another 256 MiB. That limit does not guarantee equivalent VRAM savings.
- **Measurement** records preparation phases in Clean as well as diagnostics, including mip submissions, bursts, texture drains and flips. Check display timing separately from submission timing. Near-trace markers flag eight frames on either side of the AMD trigger. More instrumentation can affect comparisons.
- **Source verification** uses the anachronic fork for the Test 14 source fetch after the original remote returned HTTP 451. The same upstream commit and tree must pass the existing ledger before patches apply.

Keep native 1920×1080 and one Unified profile. Evaluate the same 180-second manual drive against Test 13 with the same save and camera. Check average, P99, worst frame, count at or above 100 ms and minimum budget margin. No Test 14 hardware results yet.

## Test 14 results

On December 24, 2026 all three manual driving segments used Patrick Unified at 1920×1080 internally and on output. Times are intervals between Presents. The last two runs in this table include profiling overhead.

| Mode | Mean ms | FPS | P99 ms | Maximum ms | At least 100 ms | Peak local MiB | Minimum margin MiB | Pending mesh misses |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Clean | 84.89 | 11.78 | 105.15 | 132.38 | 111 | 6,618 | 473 | 2 |
| Diagnostic | 86.72 | 11.53 | 107.19 | 172.51 | 156 | 6,650 | 436 | 1 |
| AMD Profile | 87.72 | 11.40 | 108.67 | 461.15 | 212 | 6,681 | 413 | 2 |

- **Pacing.** Of 2,119 Clean intervals, 110 exceeded 100 ms and one was exactly 100 ms. Display changes reached 100 ms only 16 times. Test 13 Clean had 138 submission intervals at least 100 ms and a maximum of 179.19 ms. The two means differ by only 0.02 ms. One run per build cannot establish repeatability.
- **Correctness.** All three captures flagged pending color mesh work. Clean missed six groups in the last ten seconds, separate from its worst interval at 108.22 s. No terminal misses or clipped records appeared. Treat the measurements as provisional. Preload had skipped variants. Two mesh pipeline builds observed on the Clean route took about 4.3 and 38.5 ms. Test 15 prioritizes those keys without assuming that they caused the misses.
- **GPU.** Clean GPU busy time was 99.14%. Diagnostic timestamp coverage was 98.22% and flagged for review. Compute averaged 40.38 ms, including about 7.17 ms for ActivateRays. The mesh category measured 23.65 ms, including 8.02 ms in mesh compute. Avoid summing overlapping scopes. Both instrumented runs rejected the Final Gather flag view about twice per present. Preserve the fallback until we know the resource type.
- **AMD.** The longest profiled interval occurred at ordinal 4,751, next to the trace request at 4,750. Exclude this run from speed claims. Request-weighted cache hits in the trace were approximately 93.1% instruction, 96.8% scalar, 74.9% L0, 18.9% L1 and 68.2% L2. One trace cannot identify a single responsible pass.
- **Memory.** The Clean process peaked at 12.56 GiB resident and 19.97 GiB private commit in the manual windows. At the last session sample, the shared path had admitted 232.19 MiB cumulatively and recorded 6,102 failed attempts. Diagnostic and AMD reported 4,662 and 5,806 failures respectively. Fallback can still satisfy an allocation. These counts measure neither crashes nor bytes saved. Test 15 evaluates smaller reservations within the current total allowance.
- **Host headroom.** All 38 Diagnostic and 38 AMD hardware samples in their manual drives had at least 8 GiB of available physical memory and remaining commit. Minimum available RAM was 10,164 and 10,420 MiB respectively. Shared GPU memory already averaged about 1,594 and 1,599 MiB. These coarse samples support a bounded experiment but cannot confirm that every allocation would qualify.

## Test 15 plan

Test 15 keeps the Test 14 native 1920×1080 Unified profile, four-triangle mesh path, lighting and focus workarounds, shader policies and copied save. Use the Test 14 captures above as the comparison. [Hybrid allocator changes](../dev/test15/hybrid.patch) [Run Test 15](../dev/test15/README.md) · [Read the changes](../dev/test15/runtime.patch)

### Evidence and targets

The Test 13 Clean manual route averaged 84.91 ms. Its 175 process samples averaged 11.99 GiB resident and 19.21 GiB private committed, with peaks of 12.41 and 20.03 GiB respectively. Private commit can overlap the working set. The separate Diagnostic pass reported 10,243–11,247 MiB available system memory during the manual route. It also recorded 9,862,387 queued indirect and 2,087,141 queued direct draws in complete windows. Indirect draws account for 82.5% of these requests. Draw count alone tells us little about their relative GPU cost.

Aim for 60 ms mean (16.67 FPS), P99 below 90 ms, maximum below 100 ms with 80 ms as a stretch, and at least 1,024 MiB of local budget margin. A 60–70 ms mean would represent substantial progress. A 60 FPS frame is 16.67 ms. Keep these two goals separate. All performance targets remain unverified.

### Hybrid upload policy

Test 15 samples the local budget and host memory about once per second. On 4–8 GiB local budgets the extension enters below 1,024 MiB of margin and leaves at 1,280 MiB. It requires at least 8 GiB each of available physical memory and remaining commit, a process working set under 19 GiB and no shared pressure. Missing measurements switch off the extension.

- New shared heaps aim for 4 MiB or 2 MiB depending on unused space and can shrink further within the existing growth guard. Existing live resources stay in place. The normal shared path checks for 6 GiB of available memory and commit.
- Newly eligible 64 KiB aligned buffers above 512 KiB through 1 MiB have a 128 MiB cumulative allowance inside the existing 768 MiB ceiling. Failed placements return their allowance. The 64 MiB host upload pool may keep retired, uniquely owned buffers during local pressure while the host has room.
- The separate shader cache, shared upload admissions, resident bytes and Windows shared GPU memory measure different things. Compare minimum local margin, actual shared usage, page reads, upload waits and frame tails together. Check the session totals if the allowance is already spent before the checkpoint.

### Work in the candidate

| Area | Changes | What would justify further work |
|---|---|---|
| Patrick Memory | Runtime-only FIFO for validated shader file bytes. Supports 0, 64, 256 or 512 MiB, 8 MiB per entry and 8,192 entries. Eligible source variants share entries by path and translation generation. Each hit goes through normal decoding and validation. The independent disk persistence check still reads the file. | Compare admitted bytes, reads, hits, time, trimming and minimum free RAM. If the cache sees few repeated requests or worsens frame time, reduce or remove it. |
| Patrick Mesh | Per-thread shadow tables survey 8,192 direct and 16,384 indirect slots. Keys cover pipeline identity, shape, constants and views. Indirect entries include argument location and capacity. Only counters leave the process. | Examine same-frame and earlier-frame matches separately from collisions. Require evidence of immutable geometry before reuse. |
| Patrick Compute | Count requested and padded threads on direct thread-count dispatches with known group size. Count clamped and unknown shapes separately. | Match large padding fractions to expensive shader timings and AMD evidence before tuning individual kernels. |
| Patrick Pipeline | Shared pipeline hits borrow an existing key, avoid a string allocation and release the lock before discarding the extra description. Mip batches reserve upload storage and check the last inserted texture before a larger lookup. | Compare hit rates, insertions, trims, upload size, wave and barrier counts, list dependencies and waits with the same route. |
| Host and driver | Sample individual logical processors, page reads and pages out alongside available memory, commit, working set, process faults and shared GPU allocations. | Check CPU headroom and paging during costly windows before moving preparation work onto the CPU. |

The cache takes no upfront allocation. Each successful memory sample uses the smallest of available RAM above 6,656 MiB, remaining commit above 4,096 MiB, and room below a 20 GiB process working set. Under 256 MiB of room or missing measurements disables and drains the cache on a successful sampling lock. Budget grows to 64 MiB at 256 MiB of room, 256 MiB at 1 GiB and 512 MiB at 2 GiB. In-flight reads can temporarily retain evicted buffers. Busy locks fall back to disk or skip the sample. This is a sampled policy, so available RAM can still cross the 6 GiB goal between samples. It does not reserve 20 GiB or change Windows virtual memory.

## Test 15 results

The three December 25 driving captures used Patrick Unified on the RX 5500 XT 8 GB with 32 GB of RAM. Each manual capture lasted 180 seconds at native 1920×1080 and contained 18 complete ten-second windows. The automatic opening capture includes loading and is excluded from the driving table. The intervals below are between Presents. Minimum margin uses the changing local memory budget.

| Capture | FPS | Mean ms | P99 ms | Peak ms | Intervals ≥100 ms | Peak local MiB | Minimum margin MiB | Mesh pipeline misses |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Clean | 11.21 | 89.17 | 118.60 | 160.52 | 314 / 2,018 | 6,997 | 46 | 1 |
| Diagnostic | 11.56 | 86.53 | 109.90 | 120.48 | 210 / 2,079 | 6,516 | 556 | 7 |
| AMD Profile | 11.12 | 89.95 | 115.92 | 542.36 | 408 / 2,000 | 6,770 | 274 | 0 |

- **Performance.** Clean averaged 4.28 ms slower than Test 14. GPU busy time averaged 88.03 ms per interval (98.73%). The worst 30 seconds averaged 10.53 FPS. P99.9 reached 138.44 ms. Of 2,018 intervals, 2,003 exceeded 60 ms, with up to 747 in a row. Every interval exceeded 33.33 ms. The longest display interval was 179.60 ms. One pending mesh request affected two groups in Clean and seven affected 108 groups in Diagnostic. Treat both runs as provisional. The AMD peak occurred at Present 4,751, immediately beside the trace request. Keep it visible and separate from the Clean peak.
- **GPU work.** The AMD run timed 1,914 frames (95.7% coverage). The main queue averaged 89.81 ms, general compute 41.65 ms and mesh work 24.85 ms. ActivateRays accounted for 7.31 ms within general compute. The mesh total includes 8.36 ms of compute, 12.70 ms of raster, 3.02 ms of compaction and 0.78 ms of preparation. The 29 mesh and pixel pairs in the [reference table](../dev/test16/route-costs.csv) account for 4.50 ms of mesh compute and 7.69 ms of raster. Only part of this work could benefit from packing. The four additional compute programs account for 5.06 ms. A shader time is a measure of exposure. It cannot predict the gain.
- **Lighting and geometry.** All 4,154 Diagnostic and 3,996 AMD Final Gather view rejections involved explicit Texture2D views. Test 15 did not isolate the offending field. Prior-frame matches were below 0.001% for both direct binding keys and indirect argument locations in Diagnostic. The survey has collisions and cannot establish that geometry stayed unchanged. Identical addresses can hold different vertices.
- **Streaming.** The Clean peak at 79.43 seconds aligned with 76.30 ms of submission preparation, including 68.69 ms of upload work and 61.78 ms of mip submission across 1,442 operations. Average matched mip submission was about 1.06 ms. These times overlap. Of 313 Clean intervals at least 100 ms long with aligned mip telemetry, only 13 contained at least 5 ms of mip work. One more late interval lacked a match. Streaming alone leaves most of the sustained cost unexplained.
- **Memory.** Clean averaged 183.84 MiB live in 421.58 MiB of reserved shared space. With the extension active in all 172 samples, 5,517 placements admitted 345.19 MiB cumulatively. There were 7,165 growth refusals, no heap creation, placement or hold failures, and no large eligible placements. The RAM shader cache recorded 16 hits and 46 misses, with just 0.108 MiB of hit data. The low minimum local margin and weak reuse argue against raising the memory caps on the strength of this run.

## Test 16 implementation

[Windows instructions](../dev/test16/README.md) · [Native source changes](../dev/test16/runtime.patch) · [Build identity](../dev/test16/build.json)

Test 16 rebuilds selected translation, preparation, lighting and memory paths on the existing compatibility runtime. It keeps native 1920×1080, one Unified profile, the focus workaround, existing visual settings, frame generation off and a copied save. The changes are experimental until driving and image comparisons pass.

| Area | Implemented change | What to verify |
|---|---|---|
| Local generation | During shader preparation, join local mesh and pixel shader inputs for the 882 observed pairs plus local additions. Preserve required system values, check live components and generate the specialized compute layout and unpack shaders. | Compare generated variants, requested layouts, cache hits and accepted pipelines. Compare option 3 with option 8 at the same checkpoint. |
| Patrick Mesh | Pack up to four compatible indirect preparation records, reuse compatible argument and index storage and avoid redundant barriers. Keep ordered 16-bit and 32-bit index handling and the original path on unsupported batches. | Check dispatch counts, avoided barrier calls, mesh GPU time, missing groups and the visual markers. A software GPU replay checks synthetic triangle order and empty draws. |
| Patrick Render | Share trace samples, validity and history checks across lighting tiles, retaining the previous resolve on pipeline creation failure. Validate the actual texture mip, plane, sample count, format family and extent before a gather shortcut. | Check resolve readiness, rejected views, focus, turning lights, moving shadows, foliage and glass. |
| Patrick Compute | Use a two-entry dispatch shape lookup including segment identity and all dimensions. Reuse pure expressions for the four measured shader variants using intra-block sinking. | Compare GPU milliseconds and spans for the same program. Monitor expensive programs outside this group separately. |
| Patrick Pipeline | Add four observed keys to the priority set (309 total). Report pending and terminal pipeline misses and correlate large mip bursts with individual frames. | Require zero missed or clipped work before treating a faster drive as a result. |
| Shared memory | Reduce new heap sizes for typical 64 KiB placements to 512 KiB or 1 MiB under the adaptive policy. Skip the expensive host check when there is no space and growth is blocked. Limit the opportunistic shader RAM cache to 64 MiB. | Compare live and reserved space, combined refusals, paging, upload time and minimum local margin. The 1 GiB headroom target remains open. |

The asset cache contains locally translated shader variants with compact layout metadata. The scan accounts for up to 128 MiB of retained input with a 2 MiB entry limit and a 256 MiB asset write budget. Candidate hash prefixes select work only. Cache lookup includes the source container, translation policy, layout and pixel program. Pipeline creation checks the translated interface, group size, compute and unpack shader validation and pipeline compatibility before switching. Leave the original translation available when the source pair is missing or fails validation. Option 9 removes the active build’s generated layouts independently of shader preparation and game files.

**Remaining research.** Persistent world vertex and index buffers, conservative visibility rejection, cross-frame indirect command reuse, speculative host decoding and queue rescheduling require source identity, write tracking and synchronization evidence. This build leaves that work live. It does not reduce effect resolution, substitute cached shadows, interpolate frames or disable passes to reach a target. The phases below describe the research program. A 60 FPS result requires about 5.35 times Test 15 Clean throughput and still needs full hardware and image validation.

## Test 16 asset revision

The original `09979d005d7f` preload reported **58 candidates, 0 created, 0 reused**. It prepared 25,758 of 26,766 containers, skipped 1,008 and reported 8,765 unsupported mesh pipeline checks. Those counters describe different stages. They cannot explain which layout check failed. The old build did not record each decision.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51743714149) for `bb0857654f53` passed 3,469 native tests with 79 ignored and zero failures. Tests included synthetic shader linkage, sparse components, cache integrity, geometry range tracking and software GPU replay. A local preload and drive are still required to establish actual coverage and performance.

The [asset patch](../dev/test16/assets.patch) expands the earlier 29-pair timing shortlist to **882 exact pairs** observed in GPU phase logs across Tests 4–15. Of those, 696 appeared in Test 15 and 186 came from earlier captures. This covers 729 mesh and 778 pixel shader identifiers. Only identifiers are checked in. Source shaders stay local. The smaller route table remains the reference for cost comparisons.

The Test 15 AMD manual drive contains 500 distinct color pairs in `mesh-sensitivity.csv`. Every pair is on the revised list. Summing their frame-weighted main queue times gives 6.80 ms of mesh compute and 10.78 ms of raster. The old 29-pair list covered 4.50 ms and 7.69 ms, respectively. These values exclude mesh-only passes. They describe the work covered by the search, with no assumption that a matched pipeline can be optimized. The Test 16 report `asset-pair-costs.csv` joins manual timing to the session's preload and runtime decisions by both IDs.

- **Preparation.** Join both stages in either scan order. Check the linked pixel read mask, preserve system channels, guard positions and corner data, then validate the location of every retained component. Trim unused vertex and primitive tails where possible. For holes inside a record, skip unused writes without shrinking the stride. Use the same descriptor promotion policy as the emulated graphics pipeline. Cache ordinary and eligible indexed unpack programs separately from layout reductions.
- **Runtime.** Keep the normal path when cached code, stage linkage, binding layout, validator or pipeline creation checks fail. Distinguish compiler decisions, accepted pipelines and requested direct or indirect work. Compare options 3 and 8 on the same generation. Standard and indexed programs primarily affect setup costs. Treat direct byte reductions as estimates.
- **Evidence for Test 17.** Record the exact pair and decision during preparation and profiling. Allow up to 3,214 new pair identifiers from local drives on the next preload. Collect source range observations, repeat intervals, changed bindings, pending writes and survey cost. Break down eight compute programs by queue and dispatch shape. Preserve profiling boundaries so Clean remains the performance comparison.
- **Open questions.** How many pairs can be reduced, how often are those pipelines used while driving, and what is the effect on frame time and memory? The new reports can identify candidate ranges. A stable address does not prove unchanged contents or authorize substituting persistent geometry.

## Test 16 redesign decisions

**Design for 60 genuinely rendered FPS during sustained driving at native 1920×1080.** Keep the RX 5500 XT 8 GB and 32 GB system RAM as the reference machine. Preserve the Series S visual target, focus fix and existing save workflow. This is an architecture goal. The hardware ceiling remains unknown. Test 16 should produce a measured cost breakdown and working experiments even if the first build misses the target.

Test 14 Clean averaged 84.89 ms between Presents and 84.16 ms of GPU busy time. Reaching 16.67 ms requires roughly 5.1 times the throughput. Diagnostic general compute alone measured 40.38 ms. Prioritize reducing submitted work alongside translation costs. A mesh cache alone cannot close that gap.

### Frame budgets and proof of stability

Keep timing independent of simulation update rates. Audit fixed 30 Hz assumptions, Present pacing, input, animation, physics and streaming before changing any limit. Support independent render scheduling where the runtime permits it. Check game speed against a wall clock. Report simulation rate, rendered frames and displayed frames separately when available.

| Proposed non-overlapping work budget | 30 FPS (ms) | 60 FPS (ms) |
|---|---:|---:|
| Geometry and mesh | 8.00 | 4.00 |
| General compute excluding lighting and post-processing | 10.00 | 5.00 |
| Raster and materials | 5.00 | 2.50 |
| Lighting and shadows | 4.00 | 2.00 |
| Post-processing | 2.00 | 1.00 |
| Streaming and synchronization on the critical path | 2.00 | 1.00 |
| Other overhead | 2.33 | 1.17 |
| **Frame interval** | **33.33** | **16.67** |

Use these as starting allocations. Classify each GPU pass once, account for concurrent queues and measure CPU submission deadlines separately. Existing timestamp categories overlap. Never sum those categories to claim savings. Track 60 ms, 50 ms, 33.33 ms and 16.67 ms as separate milestones. A 60 ms frame yields only 16.67 FPS.

For the proposed stability check, repeat three warmed Clean drives of 180 seconds each from the same checkpoint, plus a cold streaming run and a representative mission. For each warmed drive require at least 60 rendered FPS on average and P99 at or below 16.67 ms using unrounded intervals. Report P99.9, worst interval, longest sequence of missed deadlines, worst 30 seconds, display pacing and capture gaps. Publish cold and mission results separately. Reject speed claims with skipped work, corrupt visuals, incorrect simulation speed or incomplete coverage. Keep the 1,024 MiB minimum local margin as a separate goal.

### Six investigation phases

1. **Measure the minimum cost.** Start from Test 15, resolve pending mesh pipeline misses and check lighting fallback reasons. Compare the same route with individual passes temporarily bypassed or simplified in diagnostic builds. Measure CPU, GPU and frame deltas for geometry, compute, shadows, reflections, lighting, post-processing and streaming. Verify downstream work still makes sense. Treat missing-image experiments as bounds only. Record interactions and avoid adding isolated gains together.
2. **Reduce game-side work.** Inventory reversible graphics settings, shader replacements, available resource interfaces, duplicated uploads, texture mip choice and distant LOD selection. Check whether existing visibility decisions survive translation. Prefer local overrides and generated intermediate assets. Keep original game files and saves intact. Prioritize by measured milliseconds per frame.
3. **Redesign Patrick Mesh and geometry processing.** Separate static and dynamic inputs. Compare persistent indexed buffers, compute expansion, conventional vertex shaders and reusable indirect commands against the existing path. Test early conservative frustum, meshlet cone and hierarchical depth rejection where safe. Preserve two-sided materials, off-camera shadow casters, animated objects and newly revealed surfaces. Measure direct and indirect cost independently.
4. **Redesign Patrick Compute and Pipeline.** Rank individual dispatches using GPU timestamps and AMD traces. Try specialized kernels, reduced padding, register and memory traffic reduction, precision changes with image checks, shared intermediates and compatible pass fusion. Test command reuse and asynchronous scheduling only after mapping producer, consumer and fence dependencies.
5. **Integrate hybrid memory.** Use Test 15 placement, paging, CPU load and reuse measurements to choose among regeneration, RAM retention and GPU residency. Trial asynchronous texture decode, bounds preparation, draw preparation and resource classification on spare CPU cores. Keep active render resources local. Cancel stale prefetch, cap uploads per frame and measure queue starvation and eviction churn.
6. **Validate visual quality and scaling.** Try cached static shadows, selective lower-resolution reflections, volumetrics, ambient occlusion and lighting, motion-aware history reuse, adaptive water, foliage and hair detail, and merged post-processing. Reset history on cuts, disocclusion and rapid motion. Keep native 1080p as the control. Evaluate reconstructed 900p or 720p and dynamic resolution separately if needed. Label internal resolution and effect scales. Evaluate optional frame generation only after stable real-frame performance, with latency and artifact checks. Generated frames never qualify toward the rendered target.

### Locally generated assets for Patrick Mesh

The first prototype should target one expensive, repeatable class of static geometry such as buildings. Prove that Patrick can identify unchanged source data before generating a persistent entry. A matching descriptor or GPU address alone is insufficient.

- **Generate locally.** Extend shader preparation with optional geometry preparation when source data is available. For streamed resources, record eligible encounters and build asynchronously from stable CPU-visible inputs. Avoid blocking GPU readbacks. Store derived vertex and index buffers, meshlet bounds and layout metadata in a separate versioned local cache. Keep per-instance transforms, visibility and dynamic materials live. Do not commit or distribute generated assets.
- **Validate and invalidate.** Key entries by source content, game build, translation version, layout, LOD and relevant shader and material variants. Include device compatibility for device-specific formats. Track writes, aliasing, streaming replacement and GPU-generated arguments. On unknown dependencies, missing data, animation, damage, stale entries or validation failure, use normal translation immediately. Retire GPU allocations only after their last fence completes.
- **Keep loads bounded.** Use atomic writes, size and integrity checks, disk quotas, pressure-aware RAM retention and a small VRAM working set. Skip caching on insufficient space. Provide a cache-only purge and an independent disable switch. Leave shaders, originals and saves untouched.
- **Prove net benefit.** Compare disabled, cold-build and warm-reuse runs with the same save and camera. Count eligible draws, hits, invalidations by reason, misses, bytes read and uploaded, build time, resident bytes, waits, CPU overhead and GPU expansion time avoided. Compare matched image and depth samples, shadow coverage and actual frame intervals. Expand only when warm reuse saves end-to-end time without unacceptable cold stalls or visual regressions.

### Test 15 evidence and initial engineering priorities

The percentages below guide investigation time. The earlier compute and mesh timing targets are intermediate checkpoints on the way to the stricter frame budgets above.

Check the Clean capture for rendering errors and missing mesh pipelines first. Compare the three frame bands using the number of aligned observations for each event. Check whether pressure, failed placements, pool churn or pipeline work occurs disproportionately in the slow band. Use the corresponding windows to inspect GPU timings, CPU saturation and paging. Repeat a promising Clean drive before accepting a change. A single combined build cannot isolate the effect of each change.

Keep hybrid uploads only if headroom improves without a repeatable pacing or paging regression. If extra shared placement has little effect, prioritize the largest measured GPU passes. Investigate indirect mesh processing separately from direct draws. Do not enable geometry reuse without a resource version and invalidation strategy. Classify rejected lighting views before attempting a new fast path.

1. **Compute (30%).** Rank shaders by GPU time, split by dispatch size and screen region where supported. Inspect register pressure, occupancy, cache behavior, memory traffic and instruction mix in the AMD trace where available. Test redundant arithmetic removal, group sizing, intermediate texture reduction and compatible pass fusion. Investigate async scheduling only after mapping data dependencies. Lighting, reflections, Final Gather and temporal reuse require motion, camera cut, disocclusion and history reset tests. Aim for 25–30 ms of compute work.
2. **Mesh (30%).** Establish source resource identity and write generations, including GPU-written arguments, transform and animation data, LOD changes and resource aliasing. Measure visibility, rejected meshlets, generated bytes and degenerate primitives with a bounded GPU sample before deciding on persistent expansion reuse. Test conservative frustum rejection, direct geometry consumption, lossless packing, batching and fewer transitions. Compare fast and fallback paths on moving vehicles, vegetation, shadows and streaming boundaries. Aim for 12–18 ms of mesh work.
3. **Memory (20%).** Keep active textures, render targets, depth and lighting in VRAM. Evaluate host retention of decoded textures and immutable geometry only when regeneration costs more than upload and invalidation. Compare reuse distance, evictions, transfer cost, memory alignment, pooling and temporary lifetimes. Trial bounded prefetch from resource access history with cancellation on route changes. Consider 1–2 GiB, then 4–6 GiB of optional caches only if repeated captures show a benefit and safe headroom. Honor a 16–20 GiB working-set envelope as a planning constraint.
4. **Pipeline (15%).** Align CPU preparation, worker load, descriptor updates, queue dependencies, transitions, GPU idle spans, residency and deferred destruction with slow frames. Test command reuse and upload coalescing where ordering permits. Consider CPU-assisted draw preparation, resource classification, static geometry preparation, texture decode and bounding-volume tests only with measured spare cores. Avoid extra readbacks. Target preparation spikes under 30 ms.
5. **Correctness (5% of investigation time, required for every change).** Keep the first eight minutes, three-minute manual segment, same save, native resolution and one profile. Check Jason's focus, turning lights, shadows, glass, motion, foliage and streaming. Back out any change that corrupts rendering. Use short deterministic diagnostic comparisons for equivalent implementations. Confirm speed changes with repeated Clean runs under comparable conditions.

### Measurement limits

The survey never skips a draw. Matching bindings can hide modified buffers, and different recording threads can miss opportunities. Frame identity is the last successful native Present at recording time. A texture pointer hit only describes lookup locality in a live batch. Mip footprint estimates use row pitch × texel height × depth and can overcount block-compressed data. Copy queue bytes are recorded copy lengths. Declared readback ranges can overlap. These values cannot be added to calculate PCIe bandwidth. Shader file reads may hit the Windows file cache. System page reads and process page faults cannot establish process-specific hard faults. Actual PCIe traffic, physical memory bandwidth, full queue dependencies, visibility, hardware occupancy and safe cache invalidation require additional hardware or resource-level evidence. Avoid attributing a hitch to a counter solely because it rose in the same window.

## Test 17 plan

**Planning status.** Keep the [Test 16 candidate](../dev/test16/README.md) unchanged during collection. Start with the Diagnostic, Clean and AMD Profile drives from the same checkpoint. If Clean reports accepted generated pipelines, repeat the drive with option 8 while keeping the cache. This compares generated assets as a group, including unpack shader preparation. Test 16 hardware results are pending.

Keep one Patrick Unified profile at native 1920×1080 with the copied save, focus fix, full lighting and shadows, eight-minute automatic capture and three-minute manual benchmark. Use the RX 5500 XT 8 GB and 32 GB of system RAM. Keep generated frames off and preserve normal simulation speed. Retain the [frame budgets and stability checks](#frame-budgets-and-proof-of-stability). Track progress through 80, 60, 50, 33.33 and 16.67 ms, alongside at least 1,024 MiB of local budget margin.

### Priorities

The percentages allocate investigation time. They do not predict performance gains.

| Work | Share | First deliverable |
|---|---:|---|
| Patrick Compute | 35% | Rank programs by sustained cost and late-frame cost. Start with ActivateRays if Test 16 confirms the ranking. Test one equivalent kernel at a time for redundant arithmetic, register pressure, intermediate reads and writes, and thread group size. |
| Patrick Assets | 25% | Identify one costly repeatable class, preferably opaque building or road geometry with stable CPU-visible source data. Measure safe reuse before enabling it. |
| Patrick Mesh and visibility | 20% | Compare compact indexed draws with live expansion. Measure rejected and submitted work separately. Investigate conservative frustum, cone, depth and distance tests in that order where valid. Preserve shadow casters, two-sided materials, motion and newly exposed surfaces. |
| Patrick Memory | 10% | Test persistent local storage, bounded host retention and a small fence-managed VRAM working set. Measure transfer costs before trying background decode, predictive prefetch, upload limits and cancellation on route changes. |
| Patrick Pipeline | 10% | Map producers, consumers, waits and transitions. Test command templates, CPU preparation, pass fusion and asynchronous scheduling only for proven compatible work. |

### What Test 16 can establish

Use Clean for pacing, memory margin and correctness checks. Use Diagnostic and AMD Profile for attribution. The [route reference](../dev/test16/route-costs.csv) covers 29 mesh and pixel pairs across two stages and six compute programs. Check the broader sensitivity tables for new bottlenecks. Timing spans can cover multiple commands. Selected compute programs report dispatch shape timing where clock coverage permits. The AMD trace samples a portion of the drive.

Generated layouts describe how to store mesh output. The preload reuse count covers translated variants. Accepted pipelines and size reductions do not count eligible draws or prove static geometry reuse. The binding survey can miss repeats when transforms change and can match the same address after its contents change.

### Required measurements and experiments

1. **Observe geometry without changing draws.** Assign a stable resource identity and range, track write generations, aliasing, streaming replacements, CPU and GPU writes, indirect argument producers and last-use fences. Separate immutable object-space data from transforms, skinning, damage, animation, material, visibility and LOD state. Count candidates, invalidations by reason, reuse distance, eligible bytes and GPU time by pass. Unknown dependencies stay on live translation. Avoid blocking readbacks.
2. **Build one local prototype.** Generate indexed vertices, indices, meshlet bounds, LOD metadata and compatible draw templates from proven stable local inputs. Keep original files and saves untouched. Use the [local generation and invalidation rules](#locally-generated-assets-for-patrick-mesh). Compare the original path, cold generation and warm reuse. Measure hits by draw and by GPU cost, build and lookup time, uploads, resident bytes, evictions and net frame time. Check matching image, depth and shadow samples on camera turns, streaming boundaries and moving objects. Expand to other structures only after passing.
3. **Attribute compute costs.** Sample dispatches by program, pass, dimensions, direct or indirect source, input and output resource versions, timestamps, queue, barriers and fences. Track sampling overhead and lost samples. Inspect wave occupancy, registers, spills and cache behavior where the trace supports them. Verify that seemingly repeated work has identical inputs and no required side effects before skipping, merging or rescheduling it. Preserve history resets on camera cuts and disocclusion.
4. **Decide on evidence.** Repeat matched Clean runs, separate cold streaming and missions, check P99, P99.9, peak, worst 30 seconds and consecutive deadline misses. Reject missing draws, simulation errors, image regressions and paging regressions. With limited VRAM, grow optional host caches from 1–2 GiB toward 2–4 GiB only if reuse pays for transfers and the measured working set permits it. Treat 1–2 GiB of streaming scratch as a separate experiment under the same total RAM limit. Never reserve these amounts up front.

The [Test 15 AMD drive](#test-15-results) measured 8.36 ms of mesh expansion, 3.02 ms of compaction and 0.78 ms of preparation. Only a portion of those 12.16 ms may be reusable. The 12.70 ms raster stage still renders the visible scene. Treat 2–5 ms net savings from a mature cache as a planning scenario and 5–8 ms as an ambitious case. Neither has been measured. The separate 41.65 ms general compute workload makes compute optimization a parallel priority.

## Test 16 driving results

December 25, 2026. Patrick Unified bb0857654f53, RX 5500 XT 8 GB, native 1920×1080. Each row is a separate three-minute manual drive. The first eight minutes include startup and are excluded. Both Clean drives flagged missing mesh work. These numbers describe the runs and need matched repeats before drawing a causal conclusion.

| Manual drive | Average ms | Average FPS | P99 ms | Peak ms | Frames ≥100 ms | Worst 30 s FPS | Lowest local memory margin | Mesh misses |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Clean, generated assets on | 87.97 | 11.37 | 113.72 | 141.28 | 224 | 10.50 | 507 MiB | 3 |
| Clean, generated assets off | 88.33 | 11.32 | 118.03 | 142.32 | 306 | 10.17 | 502 MiB | 37 |

The 0.36 ms difference in mean frame time is inconclusive. The enabled drive had fewer intervals over 100 ms and more intervals at or above 80 ms. A single comparison cannot establish that the assets caused either change. The 5 MiB difference in minimum headroom is also inconclusive. Neither run met the 1 GiB margin or 60 ms mean target.

Preload matched all 882 recorded pairs and produced 1,361 smaller layouts, 137 variants that skipped writes, 1,730 ordinary readers and 1,697 indexed readers. The Clean runtime accepted 1,106 reduced or pruned pipelines. The 13.276% aggregate layout reduction describes those pipeline records. The direct count estimate of 23,235,107,840 avoided bytes sums repeated work across the entire drive. Neither figure measures a reduction in resident VRAM. Repeated resource addresses came with changing bindings and incomplete write histories. Treating them as immutable scenery would risk stale geometry.

The AMD Profile manual drive measured 90.39 ms on the main GPU queue over 1,913 timed frames. Compute accounted for 41.18 ms. Mesh expansion took 9.08 ms, raster 13.07 ms, ordered compaction 3.15 ms and preparation 0.98 ms. The two large compute programs beginning 39f0 and 8bbc took approximately 7.28 and 2.85 ms within compute. Diagnostic measured 88.40 ms on the main queue and had four mesh misses. Its timings are review-only. These GPU windows have different boundaries from PresentMon. See the [program measurements](../dev/test17/reference.csv).

## Test 17 implementation

The [Test 17 guide](../dev/test17/README.md) covers one native profile, controls and reporting. A comparable manual driving result is still pending.

- **Patrick Compute** targets the twelve highest-cost compute identifiers from the Test 16 manual Diagnostic. They represent 18.68 ms of observed work, including costs that translation cannot remove. The translator shares overlapping constant-buffer rows, coalesces table reads where wraparound is safe, reuses block-local lane decisions, and specializes proven permutations, fields, carries and conversion cases. Per-compilation counters are collected before final optimization. Compare measured GPU time, work counts and time per span separately.
- **Patrick Assets and Mesh** use the original mesh-to-pixel link to remove interior channel gaps and unused tails. Writers, ordinary readers and indexed readers share the mapping. Position and system outputs retain their required channels. A synthetic ten-word to seven-word example reduces a group of 128 vertices and 128 triangles from 5,632 to 4,096 bytes. Actual reductions depend on each shader. The built-in list adds 3,243 recorded shader pair identifiers. The 4,125 total pairs are discovery hints. Full local inputs and settings determine cache identity. The bounded scan retains up to 256 MiB of inputs and writes up to 512 MiB of generated variants per preparation.
- **Patrick Render** prebuilds the compact raster reader alongside ordinary and indexed readers and verifies compatibility before pipeline use. The 128-face kernel combines high index bits and the cull bit in one check, masks shared-memory addresses and retains finite-position tests. Grouped dispatches, focus and lighting paths carry over.
- **Static geometry experiment** generates and retains R16 triangle indices in the existing per-slot alignment space for eligible direct, non-fused draws with 1–48 groups, 128 faces per group and up to 128 vertices. Each four-face block uses 95 exact bits covering live status, local indices and vertex count. A matching block can reuse its generated indices at that slot and ordinal. A changed block is rewritten. Positions, culling, visibility, shading and transforms remain live. Indirect draws, larger groups and smaller pools use their normal paths. No world meshes are exported and there is no cross-frame replay of transformed vertices.
- **Pipeline and diagnostics** add ten previously unprioritized pipeline keys requested during manual captures, bringing the list to 319 within the existing 320 limit. The diagnostic samples one rotating group in selected batches, with up to four samples per command list and retirement on the existing timestamp fence. Empty matches are counted separately. The model reads a 12-byte key on every lookup and writes a 12-byte key plus 24 index bytes on a miss. Logical index traffic breaks even at two-thirds matches. Actual GPU cache behavior, instructions and scheduling can change the outcome. Option 10 isolates that question.
- **Collection** shares one native and CPU data read across analyzers, streams GPU phase rows, compiles the per-frame counter and column loops with a PowerShell fallback, reuses log parsing and keeps one copy of each raw run log. Faster ZIP compression trades some file size for speed. The report includes stage timings and the console prints compression time. Diagnostic and AMD measurements use separate prior captures and unqualified comparisons do not receive scored deltas.

Keep an optimization when the same route improves repeatedly with equivalent work and image quality. Reject a lower average caused by dropped geometry, reduced resolution, missing counters or a lighter workload. Recheck slow frames and local memory margin. The immediate 60 ms target is 16.67 rendered FPS. Reaching 30 FPS needs 33.33 ms and reaching 60 FPS needs 16.67 ms.

The [Windows candidate build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51761177145) passed native tests and produced [25a47b05a72c](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/25a47b05a72cbf8ee6890bdbf5b01a63ae190670). The native log reports 3,483 passed test executions across the suites, including filtered reruns, 79 ignored and zero failed. Windows CI checks build behavior and synthetic inputs. It cannot establish performance or image quality on the RX 5500 XT.

### Test 17 startup and cache repair

The December 25 RX 5500 XT diagnostic on 25a47b05a72c ended before the full opening capture and included no manual drive. Preload reused 102,110 translations and 16,980 of 16,992 driver checks. At startup the diagnostic recorded 2,723 shader hits, zero misses, zero damaged or refused driver blobs and 667 newly created pipelines. The session separately counted 106 shader errors. The selective replay policy picked only 12 of 60,627 listed creations. By the world checkpoint Patrick had created 1,680 pipelines without a driver blob and waited 16,339 ms at the render phase barrier.

The old 256 MiB staging limit affected 574 inputs. The scanner matched 3,438 of 4,125 requested pairs. The new scanner releases a shader input when the last partner claims it and reports the peak pending bytes. The next hardware run should check the input limit, matched pairs, missing layouts, replay selection, draw drops and world wait time.

[The Windows rebuild](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51774598283) produced [a75ac62fc014](../dev/test17/build.json). The native suites recorded 3,494 successful test executions including reruns, 79 ignored and zero failed. [The cache patch](../dev/test17/cache.patch) validates content before skipping compilation, retries damaged cache publications, and permits additional synchronous graphics preloads within memory limits. The launcher now requests full replay, waits on first-use pipelines, checks the prepared inventory before play and moves compatible driver records after verification. First launch may take longer. The following drives used that rebuild.

## Test 17 driving results

On December 25, 2026 the RX 5500 XT ran three separate 180-second manual Clean drives on a75ac62fc014. All three used native 1920 x 1080 and reported zero mesh pipeline misses. The automatic opening capture includes startup and is excluded here.

| Generated features | Mean frame | FPS | P99 | Slowest frame | Minimum local budget margin |
|---|---:|---:|---:|---:|---:|
| Layouts and triangle reuse | 86.79 ms | 11.52 | 113.98 ms | 264.48 ms | -67 MiB |
| Layouts only | 87.21 ms | 11.47 | 113.78 ms | 123.09 ms | -54 MiB |
| Both off | 87.71 ms | 11.40 | 115.31 ms | 883.89 ms | +54 MiB |

A negative margin means usage exceeded the reported dynamic budget at a sample. The slowest frame with both off coincided with about 846 ms of pipeline building. Route variation, cache warming and that spike all affect this comparison. Repeat small differences in reverse order. The fastest mean still needs a 26.79 ms reduction (30.9%) to reach 60 ms.

The separate Diagnostic covered 1,913 GPU frames in 33 windows. Compute averaged 40.93 ms and the mesh stage group averaged 24.71 ms. The twelve targeted programs accounted for 18.89 ms within compute. Even eliminating that entire cost would leave a gap to the goal. GPU intervals overlap other measurements and cannot be summed with PresentMon time. Only 6.504% of sampled live triangle blocks matched. The geometry survey lacked complete write histories for every sampled draw. Repeated bindings alone cannot establish immutable geometry.

## Test 18 implementation

[Windows build 80489ed33215](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51788016877) produced the [pinned runtime](../dev/test18/build.json). Native suites recorded 3,508 successful test executions including filtered reruns, 79 ignored and zero failed. The [testing guide](../dev/test18/README.md) describes the Windows checks and hardware runs. See the manual driving measurements below.

- **Compute** targets twelve fully identified shaders. Eligible constant-buffer accesses share exact values within a basic block. Lane reads, masked permutations, bit counts and packed byte operations have specialized paths. Compare compiler counters against GPU time, dispatch counts and time per span on the same route.
- **Patrick Mesh and Render** can combine up to four independent preparation inputs in one dispatch, retaining the previous path when grouping cannot save work. Indexed raster readers use simpler addresses and combine compatible reads. The focus fix, lighting path, native resolution and triangle validation remain active.
- **Assets** adds 1,598 observed shader pair IDs, bringing the built-in set to 5,723. Up to 4,517 local IDs fit alongside them. These guide discovery. They do not guarantee that every pair is available, eligible or used. Repeated successful validation of identical reader bytes can be reused in the same process. The diagnostic now records descriptor sources, unresolved ranges, writes and cross-frame binding recurrence. Static geometry replay remains disabled until all inputs and changes can be verified.
- **Pipeline** keeps full startup replay and first-use waits. It prioritizes 295 additional stall keys and limits speculative retention by class and memory availability. The launcher can move matching driver entries and a complete creation history from the active, matching Test 17 install without mixing sessions. A return to the old test may require preparation. Always keep unique unmatched source data.
- **Memory** uses finer upload size classes and reclaims idle pool slack. The hybrid policy keeps its 8 GiB free-memory guard. Inspect pressure samples, minimum DXGI margin, refusals and slow frames together.
- **Evidence** includes a 2,372-row Test 17 Diagnostic reference, a per-program comparison, pipeline admission reports, allocation pressure, mesh preparation dispatches and separate groups of frames taking at least 100 and 150 ms. Pipeline wait counters can overlap GPU work. Keep the Clean manual drive as the performance result and AMD traces separate.

## Test 18 driving results

On December 25, 2026 the RX 5500 XT 8 GB ran three complete three-minute manual captures at native 1920×1080 with generated assets and triangle reuse. The automatic opening recording includes loading and is excluded. Clean supplies the performance baseline. The Diagnostic took a higher-traffic detour. The AMD drive ran with profiling enabled.

| Manual drive | Intervals | Mean | FPS | P99 | Peak | At least 100 ms | Min. local budget margin |
|---|---:|---:|---:|---:|---:|---:|---:|
| Clean | 2,063 | 87.19 ms | 11.47 | 113.02 ms | 322.70 ms | 213 | +298 MiB |
| Diagnostic, traffic detour | 2,093 | 85.97 ms | 11.63 | 116.65 ms | 532.30 ms | 235 | +335 MiB |
| AMD Profile | 2,020 | 89.06 ms | 11.23 | 113.14 ms | 749.41 ms | 330 | +217 MiB |

Against Test 17 Clean, mean time rose 0.40 ms. The share of intervals taking at least 100 ms fell from 11.14% to 10.32%, and minimum headroom increased 365 MiB. The Clean worst 30 seconds averaged 10.47 FPS. GPU busy time averaged 98.92%. Working set peaked at 13,906 MiB and private memory at 21,342 MiB. The native margin uses the changing local memory budget, which differs from nominal VRAM and from the less frequent log samples. The tester reported smoother motion and better textures and shadows in some areas. No isolated comparisons were recorded, so these results cannot establish which change caused an improvement.

**Typical frames.** The Diagnostic covered 1,995 GPU frames in 33 windows (95.32% coverage). Main GPU work averaged 86.29 ms, including 40.22 ms of compute and 22.06 ms for mesh stages. Mesh expansion took 8.18 ms, rasterization 11.21 ms, compaction 1.89 ms and preparation 0.79 ms. The AMD run measured 40.89 ms of compute and 25.59 ms of mesh work. Pass 39 alone took 7.79 and 7.26 ms respectively, already included in compute. Reducing 87.19 ms to 60 ms calls for 27.19 ms or 31.2%. The 14 selected programs account for 18.88 ms of the 27.44 ms listed in the Diagnostic top 40 and 19.46 ms of 27.83 ms listed on AMD. Optimizing these programs alone is unlikely to close that gap.

**Stalls.** The three longest frames coincided with approximately 225, 445 and 624 ms of GPU wait and elevated pipeline waits. These measurements overlap. Their alignment motivates prioritizing the 67 completed pipeline builds absent from earlier priority lists. It does not establish their individual cost on the critical path.

**Assets and preload.** The saved preparation recorded 102,956 cached translations, zero new translations, 16,992 driver checks and 253.2 seconds of work. All three runs selected full replay and reported zero startup and world shader misses. Unsupported variants and on-demand pipeline builds still occurred. Test 18 matched 5,728 prepared pairs and reported 37,993 local asset files. Diagnostic found standard readers for 2,578 of 2,578 lookups. Of these, 1,898 took a compact path. Grouping removed 5,766,090 of 8,009,550 preparation dispatches. This measures dispatch count, not equivalent time savings. Only 707 of 13,621 sampled live triangle blocks matched, and all 10,689,679 sampled geometry records lacked reliable write versions. Keep static geometry reuse disabled until content lifetime and invalidation can be verified.

## Test 19 implementation

The [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51800202130) produced [9a21601ea512](../dev/test19/build.json). Its Windows tests recorded 3,514 passing executions including filtered reruns, zero failures and 79 ignored. [Run the testing guide](../dev/test19/README.md) to collect hardware results. The image settings, focus fix, full pipeline replay, memory safeguards, lighting, compact layouts and raster readers carry forward.

- **Compute** extends the target set to 14 exact programs. The translator reuses eligible metadata, dimension and math results within a single basic block for at most 48 emitted instructions. It simplifies selected packed integer operations. Mutable texture and buffer results are excluded.
- **Mesh and Render** combine up to four compatible indirect 128-face indexing operations into one GPU command. The GPU computes per-draw ranges and preserves draw order and index widths. Missing bounds, incompatible batches or an unavailable program use the previous indexing path.
- **Assets** adds nine observed pairs for 5,732 built-in hints plus up to 4,508 local entries. Reader lookups avoid copying entire pixel programs to compute a key and skip ineligible layouts early. Validated entries can share the existing pressure-limited 64 MiB system memory cache.
- **Pipeline** prioritizes 67 additional observed builds plus up to 128 locally learned IDs. Non-shadow speculative capacity falls from 1,024 to 829 to reserve space. Offline preparation reuses matching driver entries and available same-key records before translating missing work. Verified replacement and bounded retry precede old-entry cleanup.
- **Measurement** adds 13 counters, per-program comparisons and a five-minute sensor and presentation window aligned to sustained geometry and the first completed manual benchmark. The Test 18 AMD recording reached PresentMon ordinal 5,500 about 11.5 seconds before the manual drive. The separate RGP snapshot now targets frame 6,400, approximately 66.6 seconds into that particular drive. The CLI and PresentMon can count frames differently.

## Test 19 driving results

December 25, 2026 · RX 5500 XT 8 GB · Patrick Unified 9a21601ea512 · native 1920×1080. Each row covers the manual three-minute checkpoint drive. Frame rate uses elapsed time across presentation intervals. The minimum margin is the smallest sampled local memory budget minus usage.

| Mode | Intervals | Mean ms | FPS | P99 ms | Worst ms | ≥100 ms | Minimum margin |
|---|---:|---:|---:|---:|---:|---:|---:|
| Test 18 Clean | 2,063 | 87.19 | 11.47 | 113.02 | 322.70 | 213 | +298 MiB |
| Test 19 Clean | 2,036 | 88.36 | 11.32 | 120.39 | 260.35 | 393 | +354 MiB |
| Test 19 Diagnostic | 2,023 | 88.91 | 11.25 | 113.55 | 161.51 | 331 | +561 MiB |
| Test 19 AMD Profile | 1,968 | 91.41 | 10.94 | 122.40 | 521.50 | 481 | −265 MiB |

Clean was 1.17 ms slower on average with 56 MiB more minimum headroom. The worst frame improved, but long frames occurred more often. Traffic and a single drive limit the comparison. Clean GPU busy averaged 98.25%. Reaching 60 ms needs a 28.36 ms reduction, about 32%. The AMD recording covered the manual segment and included an RGP trace. It ended about 27 seconds short of the full sensor window.

Diagnostic GPU timing covered 1,998 of 2,023 intervals. The main span averaged 88.83 ms, with 40.56 ms of compute and 25.40 ms of mesh work. Program `39f0e9aeb156a61c` accounted for 7.34 ms within compute. Mesh included 8.73 ms of compute, 12.76 ms of raster work, 2.99 ms of compaction and 0.91 ms of preparation. Grouped indexing avoided 6,653,551 of 9,139,078 individual dispatches. Dispatch counts alone cannot establish time saved. Test 18 Diagnostic took a different route.

All 5,732 known mesh and pixel pairs matched. The cache contained 38,023 local asset files. Diagnostic accepted 1,910 compact pipelines across 1,230 distinct compact pairs. Pipeline creation did not measure actual draw use. Only 721 of 14,139 sampled triangle inputs matched, and surveyed draw inputs lacked verified write versions. Replaying whole structures by address would risk stale geometry.

The final preload took 252.46 seconds, including 96.62 seconds of scanning, despite 102,959 cached translations and zero new translations. The three runs reported zero startup and world shader misses. Driver blobs and replay history have separate compatibility requirements.

## Test 20 implementation

[Guide](../dev/test20/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51810904023) · [Test 19 reference measurements](../dev/test20/reference.csv)

- **Preparation.** Preserve the Test 19 translator, catalogue and shader keys. A matching game, driver, inventory, replay history and work list allow a verified directory move. A journal supports interrupted transfers. Partial inputs use compatible entries before repair. Warm checks use inventory metadata. A change preserving both length and modification time can escape the quick check. The native checker reuses worker buffers and reads files in bounded parallel batches.
- **Cleanup.** After publication, remove the owned Test 19 tree, including old packages and completed local runs. Defer cleanup on unknown ownership, redirected paths, unresolved captures or additional generations. Leave the launcher save and Desktop results alone.
- **Compute and Render.** Check equivalent stencil views for Final Gather with size, plane and mip constraints. Share room lighting inputs in eligible 8×8 groups. Retain fallback paths. Keep grouped indirect indexing, lighting and focus fixes and native resolution.
- **Pipeline.** Reuse successful DXIL validation for matching generated programs in a bounded process-local cache. Keep adaptive priority and complete driver replay. Driver acceptance remains required.
- **Assets.** Carry generated program selection into recorded commands and attribute completed GPU timing spans. Track repeating bindings, constants and indirect argument locations separately from write evidence. Keep geometry replay disabled until a limited set of objects can be validated through writes, streaming, LOD changes and resource replacement.
- **Measurement.** Add 33 counters, per-drive asset evidence and comparisons to the matching Test 19 mode. The AMD recorder signals time remaining at manual completion and gives three low tones at five minutes. Performance, visual correctness and disk savings require a hardware run.

## Test 20 driving results

Five Patrick Unified captures on the 8 GB RX 5500 XT at native 1920×1080. The figures use the manual PresentMon segments, including stalls. Average FPS is the reciprocal of mean frame time. Headroom is the lowest sampled local budget minus usage during the segment. Each configuration has one recording and traffic was uncontrolled.

| Mode | Seconds | Mean ms | FPS | P99 ms | Peak ms | Headroom MiB |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic | 179.86 | 87.14 | 11.48 | 111.44 | 122.54 | 601 |
| Clean, layouts and triangle reuse | 179.88 | 90.39 | 11.06 | 115.53 | 2600.82 | 638 |
| Clean, both off | 179.82 | 85.83 | 11.65 | 107.64 | 114.20 | 740 |
| Clean, layouts on and triangle reuse off | 179.80 | 84.53 | 11.83 | 105.93 | 132.87 | 754 |
| AMD Profile, interrupted and excluded | 111.42 | 87.66 | 11.41 | 111.01 | 494.90 | 583 |

The default Clean capture has a native sampling gap above two seconds. Its mean includes the 2.6-second stall. With triangle reuse off, layouts coincided with a 1.30 ms lower mean, 119 intervals at or above 100 ms versus 155, and a higher single worst frame. The difference is too small to establish causality in one pair of drives. The fastest Clean recording still needs a 24.53 ms reduction to reach the 60 ms target and 270 MiB more minimum headroom to reach 1 GiB.

**AMD interruption.** The runtime reported a GPU hang (`0x887A0006`) on graphics submission 39349, fence 40655, with 12 submissions pending. DRED was off. The ZIP retained 1,272 manual rows, 214 sensor samples and an RGP file. The stall near the estimated snapshot frame and the subsequent hang do not establish a root cause. Exclude the partial session from route references.

**GPU costs.** Diagnostic covered 2,035 frames at 98.55% timing coverage. The main interval averaged 87.11 ms, including 40.67 ms in compute, 24.00 ms in mesh, 12.95 ms in other draws, 1.78 ms in ambient lighting and 4.41 ms in gaps. Mesh included 12.37 ms of raster work, 7.96 ms of compute, 2.81 ms of compaction and 0.86 ms of preparation. Compute programs `39f0` and `8bbc` alone averaged 7.22 and 3.21 ms. Small changes confined to mesh setup cannot close the full gap.

**Assets.** The Diagnostic recording selected generated code on 8,553,060 of 12,070,433 mesh commands (70.86%), including 8,217,443 paired commands. GPU timing recorded 2,258,331 generated compute spans and 2,379,512 reader spans. The layouts-only Clean run showed 71.02% command coverage and the disabled control showed zero. Logical traffic savings are separate from VRAM residency. Only 923 of 13,118 live triangle blocks matched. Only 606 of 5,842,051 recurring source observations also matched the full set of surveyed bindings. Matching addresses alone cannot establish that the contents stayed unchanged.

**Preparation.** Migration moved 214,171 entries including 77,640 driver blobs and removed Test 19. The logged transfer took 173 seconds. This motivates reusing a valid inventory receipt on the next transfer.

## Test 21 implementation

[Guide](../dev/test21/README.md) · [Native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51819254525) · [Test 20 Diagnostic reference](../dev/test21/reference.csv)

- **Baseline.** Use native 1080p, generated layouts and full pipeline replay. Disable triangle reuse by default. Keep controls for layouts off and triangle reuse on.
- **Compute and Render.** Use a 16×16 shared lighting tile with a halo, grouped four-cell gathers and an ordered tail. Keep a smaller fallback, guard stencil mask dimensions and formats and log the initial binding layouts of eight expensive compute programs during profiling.
- **Mesh and Assets.** Remove a synchronization step from grouped index preparation. Share survey work and track recurring inputs across recent presents, including rotating tables and incomplete dependencies. Report up to 64 candidate shader pairs. Keep static output replay off until resource identity, writes, LOD and instance dependencies can be verified.
- **Pipeline and memory.** Measure first-use readiness for replayed, shadow and other pipelines. Use one memory snapshot for physical and commit admission checks. Preserve both safety floors.
- **Cache.** Check the previous receipt and inventory before reading all payloads. Preserve full verification and repair for changed inputs. Retire only the owned Test 20 folder after migration, with guards for interrupted work and unexpected paths.
- **Recording.** Separate five-minute sensor recording from the opt-in RGP snapshot. Retain partial data and classify incomplete recordings, GPU hangs and timing gaps. Compare eligible Diagnostic GPU costs against Test 20 and flag the changed triangle setting.

## Test 21 driving results

Three manual drives at native 1920×1080 on an RX 5500 XT 8 GB with 32 GB system RAM. Generated layouts were active, triangle reuse was off and the driver replay was enabled. FPS uses total measured intervals divided by their elapsed time. Headroom is the minimum local budget margin during the drive.

| Drive | Intervals | Mean ms | FPS | P99 ms | Worst ms | Headroom MiB | Coverage |
|---|---:|---:|---:|---:|---:|---:|---|
| Diagnostic | 2,081 | 86.43 | 11.57 | 107.85 | 142.57 | 599 | Complete |
| Clean | 2,096 | 85.87 | 11.65 | 109.19 | 154.76 | 591 | Complete |
| AMD Profile | 2,099 | 85.73 | 11.66 | 107.27 | 160.77 | 617 | Manual complete, five-minute window incomplete |

The AMD present and sensor streams ended about eight and six seconds early. The manual interval is supporting evidence. The incomplete profile is excluded from five-minute comparisons.

Clean had 175 intervals at or above 100 ms. The first 150 seconds averaged 84.45 ms and the last 30 seconds averaged 93.73 ms. The comparable Test 20 run averaged 84.53 ms with 754 MiB of headroom. Work rose from about 5,575 to 5,904 mesh items per frame. The two routes do not establish a speedup or isolate a regression.

Diagnostic covered 2,002 GPU frames across 33 windows (96.2%). The main queue averaged 86.21 ms. Compute accounted for 40.45 ms, including 7.17 ms for `39f0e9aeb156a61c` and 3.15 ms for `8bbcbda6008eaa37`. Mesh took 23.52 ms across 12.12 ms raster, 7.80 ms compute, 2.74 ms compaction and 0.86 ms preparation. Other draws cost 13.13 ms, ambient 1.68 ms and gaps 4.20 ms. Comparing the eight fastest and eight slowest windows, the main queue rose from 78.63 to 92.66 ms. Mesh and other draws accounted for about 82% of that spread.

Generated assets appeared in 70.665% of surveyed Diagnostic mesh commands. All 11,883,253 surveyed input sets had unresolved dependencies. The expensive `45f081396c2c59ba` / `59b1ba494f18c894` pair cost about 2.11 ms per frame yet missed the previous shortlist. History pipelines were ready on 789 of 789 manual first requests. Diagnostic and Clean recorded no speculative graphics first requests. The AMD manual segment recorded one shadow first request, which was ready. Across the three entire sessions, history pipelines had three misses outside the manual drives. Preparation reused 214,973 of 215,005 entries and still took 659 seconds for four new pairs, including 16,992 pipeline creations.

## Test 22 implementation

[Testing guide](../dev/test22/README.md) · [Native code](../dev/test22/runtime.patch) · [Windows build and tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51918098776)

- **Compute.** Specialize resource setup for the two highest-cost programs when their signatures match. Use compact read masks, recognize compatible dual descriptor tables and skip redundant sorting for write-only uploads. Record overflow and fallback counts. The original game shader instructions remain unchanged.
- **Mesh and lighting.** Use one shared index-buffer view across compatible arena slots for direct and indirect indexed draws, with private bindings as a fallback. Keep 16-bit and 32-bit offsets separate. The lighting scan reduces group barriers from 13 to 2 and handles short gathers in order.
- **Pipeline and allocation.** Keep full replay and learned priorities. Reduce speculative shadow and other graphics retention limits from 4,096 and 829 to 1,024 and 256. Track deferred entries and first-use misses. Skip noncompetitive heaps and limit new single-page upload groups when shared slack reaches 64 MiB. Existing live allocations stay in place.
- **Assets.** Rank measured shader pairs by GPU time, including pairs absent from the binding survey. Track unresolved tables, constants, ranges and matching inputs across rotating handles. Require further proof of resource contents, lifetimes, LOD and instance identity before replaying any geometry. Full-map replay stays disabled.
- **Cache.** Move the verified Test 21 inventory, refresh small additions from the local pipeline replay and fall back to the full scan when evidence is incomplete. Preserve interrupted reports and retire the owned old folder only after verification.
- **Measurement.** Distribute native counters across eight banks and add 32 counters. Compare similar Clean workloads against Test 21 and attribute the fast-to-slow spread within Diagnostic. Add an AMD countdown, three-second margin and explicit sensor and present tail measurements. A completed timer still requires coverage validation.

The [native test run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51918098776) reported 3,538 passed, zero failed and 79 ignored. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51918098764), [Windows package and recording checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51918997197) and [shared cache checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51918997206) passed. The Windows fixtures use synthetic data and a simulated game boundary. The testing targets remain 60 ms per rendered frame and at least 1 GiB of minimum local budget headroom. See the driving results below.

## Test 22 driving results

December 26, 2026. Patrick Unified on the RX 5500 XT 8 GB at native 1920×1080. Each result uses the manual driving segment. The three routes had uncontrolled traffic.

| Capture | Frames | Average frame | Rendered FPS | Minimum local headroom |
|---|---:|---:|---:|---:|
| Clean | 2,075 | 86.70 ms | 11.53 | 559 MiB |
| Diagnostic | 2,062 | 87.26 ms | 11.46 | 584 MiB |

The AMD manual segment finished. The last present was 5.028 s short of the requested AMD window, so the comparison excludes that run. The diagnostic queue measured 87.22 ms with 98.69% timing coverage. General compute contributed 40.55 ms. The 24.45 ms mesh category included 8.16 ms of mesh compute, 2.86 ms of compaction, 12.53 ms of raster and 0.89 ms of preparation. Other draws accounted for 12.90 ms. The largest individual timed compute program, `39f0e9aeb156a61c`, contributed 7.23 ms.

Generated code was selected on 8,642,314 of 12,212,244 recorded manual mesh commands (70.768%). The root input survey found 607,838 stable observations when ignoring descriptor tables across 12,073,742 observations. All 12,073,742 had incomplete dependency information. These counts give no percentage of world objects rendered from local geometry. The Clean run was 0.83 ms slower than the previous single Clean run. Traffic and the scene prevent a causal conclusion.

## Test 23 implementation

[Guide and comparison protocol](../dev/test23/README.md) · [Runtime patch](../dev/test23/runtime.patch) · [Verified package identity](../dev/test23/build.json)

The experiment connects Patrick Assets to the ordered index pass in Patrick Render. Preload builds a catalogue from prepared pairs and the generation audit. The diagnostic drive samples input streams, output connectivity and compute resource bindings. A local library retains up to four recurrent relative triangle blocks. At the next launch the renderer compiles these into the three ordered indexing variants, checks every live candidate against current indices, vertex limits, position validity and culling, and uses the ordinary path on a miss. Positions, camera transforms, shading and rasterization stay live. A separate same-batch check can share a mesh dispatch and its index output between matching draws while preserving raster order. The control disables both experiments together.

The compute path adds a bounded lookup for small dynamic descriptor selections and traces possible producer and consumer links. Shared bindings can narrow a search, but cannot establish the bytes a program read or prove that dispatches can be removed. The timing budget motivates a separate investigation of general compute. Halving mesh compute and compaction alone would save about 5.51 ms on the measured Test 22 breakdown if no other stage changed.

The object survey samples bounded source ranges and reports incomplete, busy and changing inputs separately. Full-group output hashes can include padding and camera-dependent values. A road marker is a time correlation. Progress toward object replay requires a stable source identity, verified ranges and versions, an explicit invalidation rule and a visual comparison under camera, LOD and lighting changes. No static map coverage or Test 23 performance result has been established.

The [native Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51926695022) reported 3,546 passed, zero failed and 79 ignored. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51926695080) passed. The build tests include both index widths, culling, local shader compilation, source range checks and invalid templates. Gameplay testing on RDNA1 is still required.

## Test 23 driving results

December 26, 2026. All four manual captures covered three minutes. The native logs reported 1920×1080 throughout but the first-query message still named Test 22. The strict generation check rejected the label. These are historical measurements reconstructed from the capture and frame tables.

| Pass | Frames | Mean frame time | FPS | Minimum local budget headroom |
|---|---:|---:|---:|---:|
| Diagnostic | 2,066 | 87.1054 ms | 11.48 | 577 MiB |
| Clean | 2,096 | 85.8377 ms | 11.65 | 576 MiB |
| AMD Profile | 2,104 | 85.4705 ms | 11.70 | 605 MiB |
| Clean with local reuse off | 2,135 | 84.2848 ms | 11.86 | 599 MiB |

The enabled Clean run issued about 6.7% more mesh commands per frame. In a retrospective match, 13 of 18 ten-second windows qualified. Enabled averaged 84.7955 ms and disabled 84.2164 ms. The resulting estimate of −0.5790 ms per frame gives no evidence of a performance gain. Traffic and camera differences limit the comparison.

The AMD drive confirmed 141,604 of 430,566 sampled live first-group faces used a learned four-face pattern (32.89%). There were zero sampled index mismatches. Across the AMD session 34,578,339 eligible commands yielded zero shared dispatches. Only two shader pairs repeated a complete sampled output across epochs. The most interesting repeated connectivity still had changing vertex data. Index matches cannot be converted into map coverage or skipped mesh compute.

The AMD drive averaged 40.2246 ms of general compute, 7.5361 ms of mesh compute, 11.9019 ms of mesh raster, 2.8711 ms of compaction and 0.8491 ms of preparation. Even eliminating all mesh compute and compaction in that breakdown would remove only 10.41 ms before replacement costs or overlap. The largest remaining area is general compute. Test 23's dependency survey exhausted its row budget before the end of both profiled drives.

## Test 24 implementation

December 26, 2026. [Test 24 guide](../dev/test24/README.md) · [Native implementation](../dev/test24/runtime.patch) · [Local compiler](../dev/test24/Bake.cs)

Patrick Assets now collects complete first-group outputs after the GPU fence and validates their indices. The local compiler builds PC index buffers and retains the captured vertex records. The direct path accepts only self-contained, side-effect-free, single-group dispatches with identical outputs on separate observations and an exact matching key. A confirmed hit binds the resident record in place of two dispatches, preserving the graphics draw. Conflicting keys are blocked. A second path can use either of two frequent complete index pages after verifying live triangle words and positions. This path still runs mesh compute. The zero-hit same-batch search and four-face pattern experiment are disabled.

The guide adds road, guardrail and reference view markers. A source survey separates stable, rewritten, relocated and inaccessible ranges, including descriptor tables. The general compute survey samples through the drive, associates reads with observed overlapping writes on the same recording list and distinguishes coarse image overlap from byte-range evidence. It also compares small guarded input contents and identifies indirect arguments that still require confirmation on the GPU. No general compute program is moved to the CPU on binding evidence alone.

The new report separates generated records, sampled index coverage, resident dispatch bypasses and measured Clean comparisons. The menu preserves full pipeline replay, repairs missing shaders, consumes new geometry automatically and compares Clean on and off with one-to-one workload matching. The current generation stamp restores first-query validation. Retained base scans and subsequent pair additions are audited separately.

This trial covers observed supported geometry. It has no catalogue of named world objects or map-wide replacement percentage. Whether enough draws qualify, whether the image stays correct on RDNA1 and how much frame time changes are gameplay questions.

## Test 24 driving results

December 26, 2026. First Test 24 runtime, native 1920×1080, RX 5500 XT 8 GB. Each row uses a complete three-minute manual capture. The diagnostic drive ran without the optional view labels because AMD Adrenalin held the guide shortcut.

| Drive | Mean frame time | FPS | 99th percentile | Minimum local budget headroom |
|---|---:|---:|---:|---:|
| Diagnostic | 87.06 ms | 11.49 | 106.42 ms | 472 MiB |
| AMD Profile | 85.99 ms | 11.63 | 108.81 ms | 533 MiB |
| Clean | 86.32 ms | 11.58 | 108.63 ms | 522 MiB |
| Clean Local Off | 85.92 ms | 11.64 | 107.44 ms | 503 MiB |

Fourteen of eighteen ten-second sections met the workload tolerances. Local enabled averaged 86.7762 ms against 85.7819 ms disabled and won four of those sections. The difference of about 1 ms favors the control. Traffic and camera movement were uncontrolled. A performance benefit is unproven.

- The AMD manual capture used generated components on 70.97% of recorded commands. The Clean manual windows reported 11,515,275 ordered draws. Of these, 9,425,225 were indirect, 1,075,958 direct multi-group and 1,014,092 had external dependencies. Zero whole mesh dispatches qualified for replay.
- In the AMD manual time interval 356 of 6,081 visible first groups matched a complete index page, covering 17,856 of 431,700 sampled faces. All matches belonged to one indirect shader pair. No sampled index mismatches occurred. The native counter windows contained 6,071 verified first groups because the boundaries differ.
- Across the two profiled drives, 3,281 AMD samples repeated a triangle pattern and 2,722 also matched the group count. Only three repeated the full first-group fingerprint and count. Those were indirect calls with 30, 15 and 8 groups. Matching a first group leaves the rest of the draw unresolved. No object class or map coverage can be inferred.
- The original Clean archive held 4,984 topology-only records and no resident full keys. The AMD benchmark hit the collection limit on 5,902 of 6,071 verified groups. Both source logs also hit their 65,536-row cap, the AMD log before the manual drive.
- The AMD timing windows measured 40.60 ms general compute, 7.62 ms mesh compute, 12.05 ms mesh raster and 2.81 ms compaction. General compute sampling covered all six 30-second periods. No stable input evidence supported moving a whole program offline. The hottest measured program cost 7.12 ms and changed bindings on all 65 comparisons.

## Test 24 automatic discovery update

[Discovery patch](../dev/test24/discovery.patch) · [Cache compiler](../dev/test24/Bake.cs) · [Driving instructions](../dev/test24/README.md)

The source sampler now reserves capacity for the manual drive and rotates input ranges. Automatic discovery requires no scene labels. The optional guide moved to Ctrl+Shift+F9 with an F8 fallback using the same modifiers. Individual marker conflicts leave the remaining markers usable.

Patrick stores unkeyed topology in 448-byte records, enough for 32,768 samples in 14 MiB. The original 4,984 records would need at most 2.13 MiB in this form before merging duplicates. These sizes follow from the format. In-game speed and new hit rates still require measurements. Complete candidate geometry remains separately verified. A repeated pattern alone never authorizes vertex replay.

After a profiled drive the launcher applies new observations locally under the launch lock. Option 9 can retry this without a shader scan. Separate receipts distinguish the loaded archive from new discoveries. The next complete profiled drive compares fingerprints across drives. The next investigation is to identify reusable source ranges before view transforms, track updates and indirect arguments, and test equivalent output before enabling substitution. Profile the high-cost screen-dependent compute programs independently.

## Test 24 automatic discovery results

The final Test 24 set used native 1920 × 1080 on the RX 5500 XT 8 GB. One recording had no valid manual start and one had incomplete workload coverage. These six manual segments passed the capture checks.

| Drive | Mean frame time | Rendered FPS from mean frame time |
|---|---:|---:|
| Diagnostic, segment 1 | 88.4810 ms | 11.30 |
| Diagnostic, segment 2 | 92.3443 ms | 10.83 |
| Diagnostic, segment 3 | 94.7851 ms | 10.55 |
| AMD profile | 86.5665 ms | 11.55 |
| Clean | 85.2963 ms | 11.72 |
| Final diagnostic | 87.5103 ms | 11.43 |

The clean run is the performance reference. Traffic and driving differed across captures. Across the six manual segments, 57,236,493 of 70,323,427 ordered draws were indirect. There were zero eligible self-contained direct draws, zero full dispatch bypasses and zero source-key captures. The five profiled segments produced 1,245 full first-group matches among 32,225 verified live samples. The fraction measures sampled first groups. Map coverage remains unknown. The final archive held 24,825 topology records and zero complete replay keys.

Among 19,292 nonempty sampled indirect draws, 19,289 fit 16-bit indices using their live count. Only 5,605 used them. Applying the width rule offline to those samples reduces the logical index payload from 252,935,424 to 144,087,552 bytes (43.03%). It excludes other traffic and gives no estimate of frame time or VRAM savings. Among the same samples, 664 single-group commands matched a full page, making them candidates for the new resident index path. This justified moving the decision onto the GPU after the actual count is available. A recurring shader pair showed matching triangle connectivity with changing full first-group data. Baking complete world-space vertices for that pair would be unsafe.

In the AMD capture, general compute took about 40.46 ms per frame. Mesh compute was about 7.81 ms, mesh raster 12.21 ms and index compaction 2.84 ms. These are scoped timings and may overlap. Frame time must fall from 85.30 ms to 33.33 ms to reach 30 FPS. Removing even the entire measured mesh compute stage alone would leave a large gap.

## Test 25 implementation

- **Patrick Render** selects 16- or 32-bit index data on the GPU for eligible grouped indirect draws. The generated command includes the index view and indexed draw. Empty draws clear their commands. Unsupported plans fall back to the existing renderer.
- **Patrick Assets** emits one PC R16 index row per accepted record, verifies the source archive and derived file on subsequent launches, and promotes up to two frequent patterns to resident buffers. Exact live tests guard the single-group path. Matching commands skip expanded index writes. Full mesh dispatch replay retains the stricter input proof.
- **Patrick Compute** reuses identical resolved descriptor uploads within the same live recording scope. The two priority programs, `39f0e9aeb156a61c` and `8bbcbda6008eaa37`, get input coverage, dimensions, changed data, sampled writers and consumers. Partial observations never authorize removing a dispatch. Sampling covers up to three manual segments.
- **Measurement** reads back the 36-byte index view and draw arguments in Diagnostic, checks the selected address, dimensions and indices against live triangles, and logs validation failures separately. Clean comparison pairs only like workloads with matching executable, game cache and geometry hashes. The reported difference includes the costs of validation and binding.
- **Testing** reuses the compatible Test 24 inventory in place. New diagnostic studies are applied on exit. Diagnostic includes optional AMD telemetry. Clean on and Clean off keep the same shader layouts. The manual object survey has been retired for this test.

See the [Test 25 guide](../dev/test25/README.md) for the measurement protocol and the [native patch](../dev/test25/runtime.patch) for the implementation.

## Test 25 driving results

December 26, 2026. RX 5500 XT, native 1920 × 1080, three-minute manual drives. The original package logged a Test 24 sizing label. Both earlier logs showed the correct first and only resolution. The updated analyzer accepts the old label only for the pinned Test 25 executable. The last Diagnostic completed the manual drive but its optional five-minute AMD window ended early.

| Drive | Mean frame | Average FPS | P99 frame | Peak frame | Minimum reported VRAM headroom |
|---|---:|---:|---:|---:|---:|
| First Diagnostic | 89.39 ms | 11.19 | 110.82 ms | 120.42 ms | 486 MiB |
| Clean, local on | 88.26 ms | 11.33 | 110.58 ms | 241.73 ms | 598 MiB |
| Second Diagnostic | 88.57 ms | 11.29 | 111.10 ms | 117.20 ms | 531 MiB |

The last drive recorded 2,031 presents. GPU timing covered 96.06% with no lost marks. General compute averaged 40.20 ms, mesh compute 7.74 ms, mesh raster 14.28 ms and compaction 2.88 ms. Timings can overlap. No matched Clean local-off drive was supplied for this version.

Patrick began the last drive with 26,548 cached topology records and finished with 27,943. In the manual segment, 5,299 of 6,107 sampled live first groups matched a layout and index sequence already on disk. No complete first-group fingerprint repeated from the preceding drive. Of 1,311 sampled single-group indirect commands, 218 matched a top-two pattern, 938 matched patterns observed at least twice and 1,156 matched the inventory across 102 shader pairs. The asynchronous counter counted 217 verified PC bindings. The timestamped sample file and counter windows can differ at boundaries. These fractions describe sampled draws and cannot establish a percentage of the world.

Of 11,069,666 ordered commands, 9,043,454 were indirect, 1,042,257 were direct with multiple groups and 983,955 had external inputs. None qualified for constant-only archive replay. The live-width sample saw 2,289 empty commands out of 4,925. Suppressing those commands saves no vertex processing because the original group count was already zero.

## Test 26 implementation

- **Patrick Assets** verifies all selected PC rows against their source records. A frequency-ranked directory holds up to 32,768 patterns, including recent one-off observations. Bounded lookups can miss. Exact layout and index comparisons protect against hash collisions. The post-drive analysis models those limits before merging discoveries.
- **Patrick Render** can bind a matching local R16 row for a grouped single-meshlet indirect command. Other work keeps the live path. Same-batch sharing searches earlier compatible producers, excludes replay slots and preserves separate graphics draws. Direct and indirect reuse have separate counters.
- **Patrick Mesh** uses the prepared GPU count to suppress empty indirect commands. Diagnostic copies compare the actual dispatch word with the compact header and command. Reusing indices or suppressing an empty command never earns a full archive replay.
- **Patrick Compute** extends exact table upload reuse to eligible graphics lists. Live resources must be resolved first. The optimization reuses identical uploaded words on the same active allocation, list and heap.
- **Measurement** separates positions, attributes and primitive records for referenced elements of each sampled first group. A two-half comparison looks for stable components even when unused slots or transforms change. No digest alone permits replay.

See the [Test 26 guide](../dev/test26/README.md) for interpretation and the on/off protocol.

## Test 26 driving results

The RX 5500 XT completed a three-minute Diagnostic drive at native 1920 × 1080. PresentMon covered 179.866 seconds. The optional AMD window ended early. There was no Test 26 Clean comparison.

| Measurement | Result |
|---|---:|
| Mean frame time and FPS | 88.6483 ms and 11.28 FPS |
| 99th percentile and slowest frame | 113.57 ms and 137.76 ms |
| Frames at least 100 ms | 302 |
| GPU busy and minimum VRAM budget headroom | 98.95% and 501 MiB |
| GPU timing coverage | 98.82% |
| General compute | 40.3312 ms |
| Mesh compute | 8.2787 ms |
| Mesh rasterization | 13.104 ms |
| Mesh compaction and preparation | 3.3887 ms and 1.1088 ms |

The GPU measurements describe work on this route. They are not independent amounts of recoverable time. The five most expensive measured compute programs accounted for about 14.09 ms of whole-program timing. The largest, `39f0e9aeb156a61c`, averaged 7.23482 ms and had upstream writes and unresolved bindings on all 63 samples. Patrick cannot safely substitute stale results for this work.

- Generated layouts appeared on 8,585,350 of 12,133,207 recorded mesh commands (70.759%). The archive grew from 27,943 to 29,324 topology records after the drive. Zero complete replay keys were recorded.
- The GPU samples contained 856 verified PC index commands, including 630 beyond the former two-row selection. Of 5,141 sampled count checks, 2,444 were empty and 2,697 were nonempty. None of the empty commands earned credit for vertex work.
- Of 6,154 visible first-group samples, 3,213 matched a shape from the prior drive. Zero matched a complete prior body. The 1,185 direct and 1,368 indirect single-group observations had no complete source keys. Within this drive, 79 later samples showed matching referenced attributes with changed positions. That motivates an earlier capture point.
- The CPU survey could not determine any of 3,580 sampled indirect X counts. It observed 1,272 complete input repeats across binding changes, including 212 in shader pairs with direct single-group samples. These are input observations. They cannot establish static object identity.

## Test 27 implementation

**Patrick Render** builds a separate graphics pipeline for eligible shader combinations drawn from 73 mesh families observed in Tests 25 and 26. A generated vertex shader computes the primitive's triangle indices, checks culling and bounds, then evaluates the selected vertex with the current draw inputs. Patrick issues a triangle-list draw without the mesh compute dispatch on this path. The code rejects unsupported control flow, shared-memory and cross-lane operations, writes, unsuitable pixel requirements, binding mismatches and invalid DXIL. The ordinary renderer remains available. A trial limit of 32 attempts per native present bounds batch disruption and repeated vertex calculations.

**Patrick Assets** samples up to two root and three table buffer views before mesh emulation. It checks ownership, size and repeated reads, then writes verified snapshots through a bounded worker queue. The private 64 MiB store rechecks exact bytes before recording a match. The report joins sampled inputs to completed GPU observations by submission ID. It cannot infer which road or guardrail was drawn. A recurring input alone does not establish that every dependency is immutable. Archive replays still require a complete source key.

**Patrick Compute** uses the GPU dispatch X word as the count for eligible single-record indirect calls, including split parts. Positive X permits one record and zero permits none. The original count buffer takes precedence. Additional changes reuse identical table uploads after binding resolution and accelerate slot selection with masks covering up to 256 entries. The diagnostic tracks coverage, actual upload hits and access barriers for five expensive programs. The compute trial keeps their live shader arithmetic.

**Measurement** preserves a separate count of complete archive replays. Direct vertex draws and shared nonempty direct outputs count as avoided compute commands at recording time. The GPU survey reads the original grouped indirect X alongside emitted commands and distinguishes exact, clamped, unavailable and conflicting counts. Recent overlapping compute writes identify possible producers. The older CPU survey and GPU readbacks sample different submissions.

The [Test 27 guide](../dev/test27/README.md) describes the two-drive input check and matched Clean comparison. A positive count or a warm cache alone does not demonstrate a frame-time reduction.

## Test 27 driving results

The December 26 Diagnostic covered 1,992 frames over 179.208 seconds on the RX 5500 XT at native 1920 × 1080. No paired Test 27 Clean runs were available. The [GPU reference](../dev/test28/reference.csv) covers 1,918 timed frames in 33 windows with 96.24% timing coverage.

| Measurement | Result |
|---|---:|
| Mean frame time and FPS | 89.98 ms and 11.11 FPS |
| 99th percentile and slowest frame | 119.12 ms and 186.17 ms |
| Frames at or above 100 ms | 397 |
| GPU busy and minimum VRAM budget headroom | 98.76% and 372 MiB |
| General compute | 41.14 ms |
| All measured mesh work | 25.82 ms |
| Mesh compute, raster, compaction and preparation | 8.36, 13.06, 3.30 and 1.09 ms |
| Direct vertex candidates, translation failures, ready pipelines | 171, 171, 0 |
| Direct vertex draws, archive replays, same-batch direct reuse | 0, 0, 0 |

The 171 counts represent attempts across the session. The old report did not retain individual translation errors. All attempts stopped before interface and DXIL validation. There were 2,113 sampled local index bindings across the session. The first 17 complete 10-second intervals of the manual segment contained 998. The final interval lacked complete counters. Reusing an index buffer still leaves vertex work to do.

The pre-transform store recorded 9,991 new views. Another 4,452 observations matched 2,363 distinct records in the same launch. Capacity blocked 1,362 observations and read guards blocked 17,859. One of 3,236 visible single-group samples had an exact count and a complete set of observed views. Even that sample could have additional dependencies.

The shared directory grew from 100,003 to 197,016 shaders and from 38,121 to 76,242 layout files. Driver blobs stayed at 78,635. Preparation took 1,216 seconds including verification and reported 97,013 newly translated variants. Its 16,992 pipeline creations measure work during that preparation. File counts alone cannot establish which driver blobs were used.

## Test 28 implementation

- **Patrick Render** builds a vertex program for eligible direct, single-group draws. The translator traces the dependencies of triangle selection and live vertex output separately. It now handles additional branch joins, loops and constant-table reads. Dead lane operations and unused shared-memory declarations no longer disqualify an entire shader. Live unsupported cross-lane operations, mutable shared memory, side effects, incompatible interfaces and failed validation keep the original renderer. Individual creation attempts record the failure stage and any available translation detail.
- **Patrick Compute** can reuse a second exact table match or an unchanged portion of a two-table upload within the same active allocation and binding scope. It compares the live values and retains execution of the compute programs. Program `39f0e9aeb156a61c` alone averaged 7.46 ms in Test 27. Upload savings cannot be equated to eliminating that program.
- **Patrick Assets** increases the private pre-transform store limit from 64 to 128 MiB. It compares matching sets of observed inputs across eligible drives and records cases with changing geometry. Input observations never authorize archive replay by themselves.
- **Cache** preserves the Test 27 source identity for ordinary translations and layouts under explicit build-time source checks. The vertex compiler uses a separate identity. A matching inventory can skip preparation, a changed inventory can request targeted validation, and up to 64 newly observed pairs can take the existing incremental refresh path. Cleanup requires a known predecessor, a verified replacement and equal payloads. It publishes the new index before removing the predecessor. Unidentified files stay in place.
- **Measurement** separates session-level creation failures, recorded draws, completed GPU timing spans and complete geometry replay. A flagged partial last interval preserves the first 170 seconds of valid counters. Interior gaps and reordered samples remain invalid. The package retains the Test 27 sizing message. Its exact build and executable hash, marker order and native dimensions are checked before accepting that label.

See the [Test 28 instructions](../dev/test28/README.md) for the first drive and comparison protocol. The native build and synthetic checks cannot establish an in-game bypass count or frame-time improvement.

## Test 28 driving results

The December 26 diagnostic on the RX 5500 XT recorded 2,033 presentation intervals over 179.821 seconds at native 1920 × 1080. The following values describe this drive only. GPU categories overlap and should be read separately.

| Measurement | Test 28 |
|---|---:|
| Average FPS | 11.30 |
| Mean frame time | 88.49 ms |
| P99 / peak frame time | 110.80 / 134.44 ms |
| GPU busy | 98.99% |
| Minimum local memory headroom | 449 MiB |
| General compute | 40.45 ms |
| Mesh total / mesh compute | 25.48 / 8.01 ms |

All 171 direct vertex attempts across 73 mesh shader families encountered a live wave or quad dependency. No direct pipeline became ready. The manual segment had 199 sampled local index commands, 2,856 sampled empty dispatches suppressed and zero known nonempty mesh dispatches replaced. Among 3,091 single-body samples there were no complete sets of observed pre-transform inputs. The private bank ended at 118,375,800 bytes.

At startup there were 41,573 shader hits and zero shader misses. The driver loaded 12,508 pipelines from blobs and created 60 without one. Separately, runtime compact layout lookups and standard reader hits were both zero across 1,755 requests, even though 76,242 files were available. Of the compact requests, 356 had no smaller layout available. The remaining 1,399 need a verified layout lookup. The logs do not establish why the exact entries missed.

## Test 29 implementation

- **Patrick Mesh** reconstructs supported logical 32- and 64-lane operations in the direct vertex translator, including lane selection, quad exchange and bounded votes. It retains the fallback for unresolved control flow, unsupported operations, excessive expansion or an invalid graphics pipeline. The trial targets nonempty single-group direct calls. It calculates current positions on the GPU.
- **Patrick Assets and Render** check the exact key for each eligible layout and reader. A missing or rejected entry can be generated from the live mesh, pixel code and layout, checked and persisted. Reports distinguish existing entries, repair attempts, final layout acceptance and use during the drive.
- **Patrick Compute** can combine two exact private table spans from different uploads on the same recording list, serial, heap and active allocation. The report counts avoided upload bytes separately from GPU timing.
- **Discovery** concentrates more samples on direct single groups. It records why a view cannot be read, compares partial observations across epochs and retains a separate history for complete sets. The local pre-transform bank grows only on distinct records, up to 192 MiB. Unverified views remain excluded from replay.
- **Shader preparation** can import an intact Test 28 receipt and retain a checked per-container index. An append verifies the old prefix and selects new IDs and changed variants. An interrupted pass retains the last published state. Rechecking an unchanged verified history skips the native selector.

See the [Test 29 guide](../dev/test29/README.md) for the verification route. Actual bypasses, image quality and frame-time changes require hardware measurements.

## Test 29 driving results

Two native 1920 × 1080 Diagnostic drives on December 26, 2026. The table uses the three-minute manual segments. Pipeline creation is counted across the session. GPU categories come from timed windows and can overlap.

| Measurement | Drive 1 | Drive 2 |
|---|---:|---:|
| Average FPS | 11.29 | 11.35 |
| Mean frame time | 88.611 ms | 88.130 ms |
| P99 frame time | 112.33 ms | 108.14 ms |
| Maximum frame time | 242.307 ms | 117.021 ms |
| GPU busy | 98.78% | 99.25% |
| Minimum local memory headroom | 460 MiB | 523 MiB |
| General compute | 40.90 ms | 40.34 ms |
| Total mesh work | 25.15 ms | 25.58 ms |
| Mesh compute, included above | 8.03 ms | 7.99 ms |
| Direct vertex pipelines ready in session | 53 of 187 | 49 of 183 |
| Direct offers | 453,341 | 439,334 |
| Direct draws replacing mesh dispatches | 64,896 | 65,280 |
| Offers refused by the per-present limit | 388,445 | 374,054 |
| Direct binding failures | 0 | 0 |
| Resident index pages at launch | 0 | 9,110 |
| Compact pages after exit | 9,110 | 14,194 |
| Archived full geometry replays | 0 | 0 |

The second drive recorded 680 sampled PC index commands and reobserved 3,423 pages. None of the 935,184 external-input draws in the marked replay report had the complete source identity required for archive replay. Both sessions had 123 direct translation refusals and 11 position guard failures. A trailing partial command in the second indirect log obscured 24,935 complete records. The observed difference between drives cannot establish an FPS gain from caching.

## Test 30 implementation

- **Patrick Render** raises the eligible single-group direct draw ceiling from 32 to 256 per present across recording threads. Diagnostic mode holds back the live vertex shortcut on one present in sixteen. Separate counters distinguish control offers, refusals and real direct draws. Nearby frames with similar offer counts give a directional comparison only.
- **Patrick Mesh** extends translation to selected control-flow joins and first-active-lane cases, adds direct candidates seen in the Test 29 drives and reports failures while building or validating the position guard. Ambiguous control flow and unsupported resource dependencies retain the existing emulation path.
- **Patrick Assets** preserves the constants-only replay path. The new path binds a private snapshot for eligible read-only root buffers and includes the complete contents, binding structure, shader, layout and inline constants in the replay identity. It limits snapshot attempts to eight per present and 64 KiB per candidate. Keyed captures receive priority. The compiler requires matching output across distinct observations, rejects conflicts and publishes verified vertex and index data for later launches. Mutable resources, unresolved descriptor tables, indirect and multiple-group work stay live.
- **Patrick Compute** retains newly uploaded fragments of split private tables for exact reuse within the same list, serial, heap and allocation. The reports distinguish avoided upload bytes from GPU execution time. General compute remained the largest measured category in Test 29.
- **Storage** moves the owned Test 29 inventory under SharedCache with a resumable journal, metadata verification, owner checks and conflict refusal. It retains the per-record shader ledger. New direct vertex translations have separate keys.
- **Capture** preserves complete rows preceding an interrupted final write. Invalid complete rows still fail validation. Incomplete input histories cannot replace the prior baseline.

See the [Test 30 guide](../dev/test30/README.md) for the two-drive verification procedure. Actual replay coverage, visual correctness and frame-time changes require measurements on RDNA1.

## Test 30 driving results

Recorded December 26, 2026 on build `423c06de508e`. All four manual segments covered 180 seconds at native 1920 × 1080. The last column measures the smallest observed margin to the dynamic graphics memory budget.

| Drive | Mean ms | Average FPS | P99 ms | Peak ms | Frames ≥100 ms | Direct draws | Full archive replays | Min headroom |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 88.29 | 11.33 | 110.88 | 120.36 | 252 | 443,391 | 0 | 453 MiB |
| Diagnostic 2 | 89.04 | 11.23 | 110.04 | 129.59 | 293 | 450,243 | 0 | 451 MiB |
| Clean, direct and local on | 88.49 | 11.30 | 109.41 | 117.17 | 280 | 477,623 | 0 | 552 MiB |
| Clean, direct and local off | 87.32 | 11.45 | 111.39 | 164.92 | 210 | 0 | 0 | 543 MiB |

The enabled clean drive took 1.17 ms longer per frame on average. It had a lower P99 and peak. This pair changed several features together and traffic was uncontrolled. External batch flushes rose from roughly 43 to 139 per frame and single-draw batches from roughly 5 to 40. These observations motivated a scheduling experiment. They do not establish the cost of each bypass or a repeatable frame-time difference.

Of 221 direct pipeline attempts in the second diagnostic session, 156 succeeded. Ambiguous first-lane participation blocked 18 attempts. A position guard could not preserve the pixel interface on another 47. During the marked drive, 98,355 offers hit the limit. The 0.90 ms per frame measured in direct raster spans describes time spent drawing. The emulation time avoided remains unknown.

Across both diagnostic sessions 2,170,782 archive candidates hit the indirect-input check and none had a complete input snapshot. Of 26,144 guarded views examined, 26,093 used slot 1. Index and layout reuse alone cannot prove that a whole object can be drawn from disk. Neither session reported a hit from the newly retained partial compute uploads.

## Test 31 implementation

- **Patrick Render** resolves eligible read-only stages when recording commands. An open mesh batch can now carry those direct draws alongside viewport, blend, stencil, scissor and depth changes in raster order. An intervening direct draw invalidates the unpack shader's previous graphics bindings. The immediate and emulation paths remain available. The scheduler admits up to 256 direct draws per present. It charges four units when it detects an open, short queue with incompatible stages and one otherwise. These weights estimate cost at admission. A full queue or a late binding failure can still cause an immediate flush at the one-unit rate.
- **Patrick Mesh** adds bounded first-active-lane handling for supported acyclic joins and recognizes rasterizer-supplied front-face, sample-index and coverage inputs in the direct position guard. Loops, unsafe reads and unsupported signatures still fall back. Only the direct shader cache identifier changes.
- **Patrick Assets** separates overlapping replay blockers and samples up to 16,384 small slot-1 views per diagnostic process. Retirement compares up to 1,024 bytes per view in memory. Reports contain session-local identifiers, sizes and outcomes. They do not contain the sampled buffer contents. The comparison does not authorize geometry replay.
- **Patrick Compute** replaces unused partial-upload retention with a third complete placement in each bucket. Five high-cost programs are sampled on adjacent presents. A changed binding or constant is evidence of change. An unchanged binding cannot prove the contents remained unchanged.
- **Measurement** replaces fixed single-frame controls with eight consecutive control presents at a varying offset per 128 presents. The report compares the middle four frames with matched neighboring windows and records all-on comparisons where available. Clean runs hold the archive and layouts fixed and vary only the direct path. The direct comparison matches the same ten-second route positions within 10% estimated mesh demand, counting bypassed draws back into the workload. It does not select on batch count. The program comparison uses Test 30 diagnostic drive 2.
- **Storage** keeps the permanent SharedCache owner and the existing replay ledger. Test 31 can read the verified Test 30 discovery index and writes a separate rolling index. Option 1 checks for changed work and keeps compatible pipelines, geometry and shader records.

[Test 31 instructions](../dev/test31/README.md).

## Test 31 driving results

December 27, 2026. Four 180-second manual drives on the Radeon RX 5500 XT 8 GB at native 1920 × 1080. The opening recording is excluded. Diagnostic totals include instrumentation. GPU timings use completed measured spans.

| Drive | Mean frame | FPS | P99 frame | General compute | Mesh compute | Entire mesh path |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 90.92 ms | 11.00 | 114.66 ms | 40.85 ms | 8.54 ms | 27.77 ms |
| Diagnostic 2 | 88.62 ms | 11.28 | 115.71 ms | 40.48 ms | 7.68 ms | 25.58 ms |
| Clean, direct on | 89.41 ms | 11.18 | 116.98 ms | — | — | — |
| Clean, direct off | 89.46 ms | 11.18 | 118.83 ms | — | — | — |

- Direct on replaced 497,444 live mesh dispatches. Of those, 489,117 stayed in the ordered batch. Neither clean drive replayed a complete archived mesh. Each had 24,419 resident index pages.
- Only seven of 18 ten-second windows matched the workload guard. In these windows the direct-on drive averaged 92.85 ms and direct-off averaged 90.92 ms. The whole-run means differed by only 0.05 ms in the other direction. Traffic and scene variation preclude a speedup claim.
- Both diagnostic sessions prepared 204 of 222 direct candidates. Eighteen hit the translation limit. Across both, the GPU survey reported 25,975 unavailable candidate views. A final partial tile record outside the second drive also interfered with discovery reporting.
- Mesh compute is one part of geometry processing. The second diagnostic included 13.62 ms of raster work, 3.23 ms of compaction and 1.05 ms of preparation within its 25.58 ms mesh total. Replaying a static object can still require transforms, clipping, depth, shading and drawing. There is no measured basis for subtracting that entire total.

## Test 32 implementation

[Menu and test procedure](../dev/test32/README.md) · [Native changes](../dev/test32/runtime.patch) · [Timing reference](../dev/test32/reference.csv)

1. **Patrick Compute** tests equivalent integer masks, guarded branches and select operations in `39f0e9aeb156a61c`, `8bbcbda6008eaa37` and `776d835da5ffa646`. The second diagnostic measured 7.11, 3.16 and 1.33 ms per frame respectively. Combined time of 11.59 ms describes the complete programs. The compiler changes address a subset of that time. Candidate DXIL is validated before use and can fall back to the prior lowering. A bounded first-lane analysis also handles shared mesh control-flow paths.
2. **Patrick Render** tests nine indirect mesh shader families. The grouped preparation shader checks the original group count on the GPU. A supported single group can use a direct vertex draw, with the emulated dispatch and indexed draw suppressed. Other counts, unsafe bindings, incompatible plans and discovery samples retain the existing handling. Across both Test 31 drives, these families accounted for 1,653 of 3,033 single-group indirect samples (54.5%). This is a sample share, and the runtime may reject individual commands. The two render paths share the resolved mesh bindings when their root layouts and shader variants agree. A separate sample verifies the argument words after the fence retires. Combined raster timings cannot attribute all time to either choice.
3. **Patrick Assets** can observe more held, uploaded and shared GPU views. A paired view and its geometry sample must share an input ID. The dedicated 32 MiB GPU input file is separate from the 192 MiB CPU input bank. Rollover replaces a full diagnostic bank only after validating the replacement. It does not replace the playable geometry archive. Repeated bytes alone never authorize replay.
4. **Diagnostics** sample selected SRVs and original indirect arguments from five programs on adjacent manual epochs. Only comparisons and dispatch dimensions enter the compute log. Partial views rotate through beginning, middle and end across surveys. Sampling adds work, so compare performance only with clean drives. The discovery parser tolerates a timestamped partial final row after the measured interval and still rejects in-window damage.
5. **Launch and comparison** keep the shared shader family. A versioned receipt selects the three changed compute programs from compatible recorded history once, alongside new records and changed variants. The launcher keeps the manual three-minute recording, five-minute diagnostic window and two clean options. The clean comparison requires matching runtime, archive and cache identity.

[Windows build and native tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52089620353) passed for `2fbbef2af351`. [Shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52089620397) and [isolated Windows reporting tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52089933143) also passed. Test 32 gameplay measurements are pending. The next decision depends on matched frame times, GPU argument evidence, repeated geometry inputs and visual consistency.

## Test 32 driving results

December 27, 2026 · RX 5500 XT 8 GB · 1920 × 1080 native · four complete 180-second manual captures. Diagnostic timing includes additional instrumentation. The clean runs both used the Test 32 renderer. Base Compute selected the previous compiler for three programs.

| Drive | Frames | Mean | FPS | 1% low FPS | P99 | Slowest frame | GPU busy | Minimum sampled VRAM margin |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 2,008 | 89.59 ms | 11.16 | 8.38 | 115.71 ms | 140.96 ms | 98.82% | 258 MiB |
| Diagnostic 2 | 2,012 | 89.39 ms | 11.19 | 8.82 | 110.36 ms | 119.99 ms | 99.03% | 504 MiB |
| Clean | 2,022 | 88.98 ms | 11.24 | 8.53 | 111.97 ms | 153.49 ms | 99.01% | 648 MiB |
| Clean, Base Compute | 2,010 | 89.49 ms | 11.17 | 8.46 | 112.44 ms | 165.98 ms | 99.11% | 554 MiB |

The table uses each manual segment’s summary. Average FPS is 1,000 divided by the unrounded mean interval in milliseconds. The memory margin is measured against the current driver budget. The separate VRAM monitor samples at different times.

- The full clean difference was 0.51 ms per frame. Seventeen of 18 ten-second windows matched at the same route time within 10% of estimated mesh demand. Test 32 was faster in 12. The frame-weighted difference was 0.81 ms in those windows and the median paired difference was 0.60 ms. Traffic and scene variation remain uncontrolled. The optimized run also had 310 frames at or above 100 ms versus 303 in the comparison.
- The manual intervals recorded no shader cache misses, shader errors or compute pipeline misses. The clean optimized interval had one pipeline history miss. Whole-session counters also cover startup and other work outside the scored drives. Each session recorded 595 to 597 shader errors in total. Those totals require separate investigation and cannot explain the driving time on their own.
- General compute cost 39.45 and 40.74 ms per frame. The three targeted programs accounted for 10.83 and 11.70 ms of that total. The most expensive, `39f0e9aeb156a61c`, cost 7.32 and 7.22 ms across two spans per frame. The compiler recorded no select simplifications for this program. The two smaller targets each recorded six per reported variant. Work also changed between drives. Nonempty `776d` argument samples rose from 29 of 62 to 51 of 64.
- The two mesh totals were 28.41 and 26.22 ms. The second included 7.67 ms of mesh compute, 14.31 ms of raster work, 3.17 ms of compaction and 1.07 ms of preparation. Removing all 7.67 ms in isolation would still leave roughly 82 ms. Static reuse must pay for its own lookups and uploads and can still require transforms and shading.
- In the two diagnostic segments, 1,013,094 of 1,804,797 prepared indirect commands recorded both conditional paths. The other 791,703 (43.87%) used the original path. The GPU reported 1,176 single-group substitutions, 910 empty records and 2,188 multi-group records in 4,274 samples, with zero conflicts. This sample rate describes only those records. It is not a share of the world or a timing measurement.
- Clean drives bypassed 494,327 and 486,067 live dispatches through direct vertices. Short diagnostic windows with both direct routes disabled were faster in 23 of 29 comparisons. Their median lead of 1.53 ms was smaller than the 2.05 ms median absolute difference across 57 nearby all-on comparisons. Overhead deserves further testing. The clean pair cannot isolate these routes.
- The resident index inventory rose from 24,419 to 30,334 pages. The second session matched 211 distinct prior-launch GPU input records totaling 22,976 bytes. There were **zero full archived mesh replays**. For one frequent mesh, the first three observed views repeated across epochs in 27 distinct sets. Twenty-four preserved topology but changed the vertex body. Three changed topology as well. Reusing the full output based on those inputs could draw incorrect geometry.
- Of 315 adjacent comparisons of small 16-byte views, every pair had identical data despite a changed binding. The large 640 KiB view changed in 16 of 63 comparisons, sampling just 256 bytes each time. Neither observation proves redundant computation.

## Test 33 implementation

[Testing guide](../dev/test33/README.md) · [Native changes](../dev/test33/runtime.patch) · [Reference from diagnostic 2](../dev/test33/reference.csv)

1. **Patrick Compute** follows integer expressions through bounded single-predecessor paths in the three selected shaders. It simplifies proven comparisons and ranges and reuses matching descriptor metadata where the translator identifies an immutable host read. Joins and unsupported operations stop reuse. The build preserves Test 32 translation identities for the control and direct vertices. Candidate validation can fall back to Test 32. Compiler counters precede final driver optimization.
2. **Indirect rendering** keeps eligible ordered records in the group when legacy commands need their own preparation. It permits sparse groups only where a direct trial can benefit. Matching stage bindings can use the snapshot already held by that same draw. The GPU check distinguishes single-group substitutions in the additional paths, invalid arguments and draws that retained normal execution. A rotation change affects which records are sampled.
3. **Patrick Assets** attempts to capture five descriptor sites on the same command for mesh `45f081396c2c59ba`. The reports distinguish reused inputs, stable topology and identical observed output, including across launches. These records never authorize replay by themselves. The local index directory packs two checked offsets into one field, reducing each entry from 20 to 16 bytes and saving 512 KiB at the observed directory capacity. The existing on-disk geometry format and index checks stay in place.
4. **GPU evidence** compares four 256-byte pages of the large `39f0` view at a time, one per quarter, with new positions for subsequent epoch pairs. The readback limit remains 4,096 compute samples. Raw compute pages stay on the PC. The control summary reports both signed differences and nearby all-on variation.
5. **Cache and comparison** keep SharedCache in place. A versioned receipt requests a one-time refresh of the three target programs from compatible recorded history. Successful unchanged receipts skip replay. Identity changes and damaged records can require repair. Both clean options use the Test 33 renderer. Only the compute selection changes. The 60 ms target remains unverified.

The [Windows candidate build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52101454790) passed 3,622 native tests with 79 ignored. The checks include mixed indirect preparation on WARP, stale argument rejection, scoped compiler rules, cache identities and readback bounds. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52101454784) and [isolated script tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52101942143) passed. The first script run caught a bad expectation for the existing 32 resource counters. The report and its fixture now use the original count. Performance and visible output still require a drive on the RX 5500 XT.

## Test 33 driving results

December 27, 2026 · Radeon RX 5500 XT 8 GB · 1920 × 1080 native · four complete three-minute manual captures. Both clean drives used the same Test 33 renderer. The compiler setting differed on three programs.

| Drive | Frames | Mean | FPS | 1% low FPS | P99 | Slowest frame | GPU busy | Minimum sampled VRAM margin |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 1,998 | 90.04 ms | 11.11 | 8.38 | 114.16 ms | 140.30 ms | 98.95% | 505 MiB |
| Diagnostic 2 | 2,010 | 89.50 ms | 11.17 | 8.64 | 112.28 ms | 127.43 ms | 99.11% | 561 MiB |
| Clean, Test 33 compute | 2,005 | 89.71 ms | 11.15 | 8.57 | 111.90 ms | 125.09 ms | 99.13% | 612 MiB |
| Clean, Test 32 compute | 2,025 | 88.82 ms | 11.26 | 8.25 | 113.03 ms | 164.27 ms | 99.03% | 612 MiB |

- **Compiler decision.** The Test 33 pass averaged 0.89 ms slower over the full drive. It won 5 of 11 matched ten-second windows and averaged 0.52 ms slower on those windows, with individual differences spanning both signs. It had a slightly better P99 and a lower worst frame. One comparison with uncontrolled traffic gives no reliable speedup. Both Test 34 arms use the Test 32 compiler.
- **GPU cost.** General compute averaged 40.62 and 40.49 ms per frame. Program `39f0e9aeb156a61c` alone cost 7.22 and 7.09 ms. At least one of four sampled pages of its 640 KiB view changed in 13 of 31 and 12 of 31 comparisons. Only 124 page positions per drive were covered over time. Replaying an entire output based on unchanged samples would be unsafe.
- **Rendering.** Mesh work averaged 27.20 and 26.74 ms, including 7.87 and 7.60 ms of mesh compute and 14.87 and 14.85 ms of mesh raster work. Ordinary draws cost another 12.87 and 13.25 ms. In the second diagnostic, the slow and fast groups of GPU windows differed by 17.20 ms. Mesh raster accounted for 5.16 ms of the gap, ordinary draws 4.62 ms and general compute 2.56 ms. This motivates measuring pixel and vertex work alongside compute.
- **Direct and indirect commands.** The diagnostic segments recorded 455,958 and 452,819 live direct vertex draws. All 1,710,357 prepared conditional commands across both segments recorded both paths. Test 32 had retained only the original path for 43.87% of prepared commands. The GPU observed 2,239 single-group substitutions in 7,528 retired samples (29.74%) with zero conflicts. These samples describe conditional arguments. They neither measure frame time saved nor estimate map coverage.
- **Geometry.** Neither diagnostic found a resident full-mesh replay key. The first collected 161 complete five-site observations and the second collected 157. No complete set matched across launches. Smaller combinations showed stable index patterns with different transformed vertices. The CPU input bank occupied 192,417,488 of 201,326,592 bytes after the second drive, leaving about 8.50 MiB. Prioritize distinguishing changed vertex data from repeatable topology before expanding storage.
- **Cache.** The manual intervals recorded zero shader misses and zero shader errors. The full sessions recorded 595–597 shader errors each. The raw counters reached 595 or more within the first 25 seconds of every native recording. The base-compute run later added two outside the scored interval. Startup shader misses fell from 139 on the first launch to zero on the following three. No startup cache damage or shader store failures were reported. The errors still warrant a separate startup investigation. The two clean runs each reached a minimum sampled margin of 612 MiB, below the 1 GiB goal.

## Test 34 implementation

[Testing guide](../dev/test34/README.md) · [Native changes](../dev/test34/runtime.patch) · [Reference from diagnostic 2](../dev/test34/reference.csv)

1. **Patrick Compute** retains up to eight recently displaced descriptor entries. Reuse requires a live upload allocation with matching scope and a comparison of the descriptor words. The paired lookup also tests aligned prefixes and suffixes of different-size tables. This reduces the opportunity for redundant host uploads. It does not remove GPU compute work. The diagnostic now tracks 20 programs including eight additional indirect argument targets and expands sampling of the large `39f0` inputs.
2. **Patrick Render** restricts direct vertex draws to the ordered path so an immediate substitution cannot force a batch flush. Adjacent compatible draws reuse unchanged root parameters after state checks. The limit stays at 256 direct draws per present. Conditional substitution trials focus on `45f081396c2c59ba` and `82585ef9bcdc4f9f` based on Test 33 sample volume and single-group frequency. Other families keep normal emulation. Per-route records distinguish actual sampled outcomes from CPU preparations.
3. **Raster diagnostics** sample pipeline statistics for ordinary draws, mesh draws and conditional pairs. Up to four queries per list and 8,192 per session record primitive counts, clipping, vertex invocations and pixel invocations. Results are read at existing retirement points. Reports include losses, failed allocations and whole-pair timing. Pixel invocations alone cannot establish overdraw or the time a particular sample took. Clean runs exclude the new GPU queries.
4. **Patrick Assets** increases sampling for the target mesh and reserves the remaining portion of the last 24 MiB and 16,384 IDs of the existing CPU bank for priority views. Routine additions have a 4 MiB per-launch allowance. Existing records stay in place. The local analysis compares nine combinations of input sites and eighteen 16-byte blocks within the changing 288-byte view. Reports contain counts. Private input bytes stay local. These observations cannot authorize a replay.
5. **Clean comparison** keeps the same compute code, SharedCache, generated layouts and local geometry on both drives. Option 4 disables live direct draws and conditional direct substitutions together. The report requires matching binary, cache and geometry identities, complete manual windows, no conflicting samples, both paths used when enabled and zero recorded uses when disabled. It compares the same ten-second windows within 10% estimated mesh demand. Positive savings mean the direct routes were faster. This experiment measures their combined effect. GPU timing, image quality and the 60 ms goal still require hardware testing.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52109097344) passed 3,630 tests with zero failures and 79 ignored, including WARP binding replay, descriptor scope and byte checks, root layout compatibility, query readback layout and local bank admission. The first attempt encountered an HTTP 503 while fetching FidelityFX. The retry completed with the original dependency checks in place. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52109097298), [shared cache check](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52109771523) and [Windows script tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52109968851) passed. The topology corruption test now damages the record selected by the current comparison. The clean comparison also rejects stored results missing either enabled command type.

## Test 34 driving results

December 28, 2026. Two diagnostic launches on the RX 5500 XT 8 GB produced three complete three-minute captures at native 1920 × 1080. No clean comparison was recorded. Different traffic and capture overhead limit comparisons. The second manual segment in launch 2 had no matching five-minute AMD sensor window. Headroom below comes from sampled runtime budgets.

| Launch / manual | Frames | FPS | Mean ms | 1% low FPS | P99 ms | Peak ms | GPU busy | Min VRAM margin | General compute ms | Mesh total ms | Mesh compute ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 / 1 | 2,015 | 11.20 | 89.31 | 8.68 | 109.16 | 164.40 | 99.15% | 635 MiB | 40.74 | 26.02 | 7.67 |
| 2 / 1 | 2,037 | 11.32 | 88.32 | 8.34 | 111.02 | 163.12 | 98.98% | 562 MiB | 40.37 | 25.71 | 7.56 |
| 2 / 2 | 1,909 | 10.61 | 94.22 | 5.95 | 124.30 | 280.40 | 98.30% | 145 MiB | 40.39 | 30.65 | 9.50 |

Mesh compute is included in the mesh total. GPU spans cover sampled frames. PresentMon supplies the frame intervals. [Reference data](../dev/test35/reference.csv) uses launch 2, manual 1 for descriptive comparisons.

- General compute stayed close to 40 ms across the three captures. The most expensive individual program, `39f0e9aeb156a61c`, took 7.12, 7.16 and 8.61 ms. It writes buffers with atomics and feeds later work. Two sampled input views changed on 85 and 80 of 92 observed pairs. Reusing its prior output without rebuilding dependencies risks incorrect lists.
- The second manual capture in launch 2 added 5.74 ms to sampled main GPU time. The mesh subtotal grew by 4.94 ms. Square depth-only mesh submissions rose from about 2.76 to 3.69 million. The counts motivate an experiment. They cannot identify exact shadow cost.
- The conditional path recorded zero commands across 2,947,478 deferred trial candidates in the manual captures. Turning direct routes off was faster in 30 of 44 short comparisons. Run-to-run variation and the lack of clean runs leave the overall benefit uncertain.
- The launches shared 14 complete single-group output fingerprints. These occur after transformation. No resident full-geometry replay key was established. The second survey reached the 32,768-entry limit. Coverage of the world remains unknown.

## Test 35 implementation

[Windows instructions](../dev/test35/README.md) · [Native changes](../dev/test35/runtime.patch) · [Comparison](../dev/test35/Speed.ps1) · [Geometry evidence](../dev/test35/AssetProof.ps1)

1. **Patrick Compute** reduces actual dispatches for ten selected image programs. Four small tiled passes and one larger tiled pass can refresh once in three frames. Five full-size passes can refresh twice in three. The runtime checks program identity, shape, output resources, recurrence and age. Cold, discontinuous and unrecognized targets refresh. The selected work cost 9.46, 9.26 and 7.57 ms in Test 34. Applying those intervals arithmetically suggests 5.14, 5.00 and 3.80 ms of potential savings before overhead and fallback. A repeated target does not guarantee valid contents. Image corruption is possible.
2. **Patrick Render** adds a Combined mode that can omit depth-only mesh submissions in later aligned square tiles or array slices. It preserves indices 0 and 1 and rejects small or partial tiles. The order is a heuristic. Missing shadows and incorrect depth are possible. Full effects remain available in the control. Both use the same native resolution, shader formats, pipeline history, generated layouts and local geometry.
3. **Patrick Assets** records bounded single-group indexed geometry with referenced vertex bytes and a live triangle mask in a private local archive. The limits are 32 MiB and 16,384 records. The next diagnostic can draw a prior record into a separate 32 × 32 depth target. Input assembly and vertex counters verify GPU execution. An archive check and a byte-identical live match receive separate counts. This test still runs the original mesh work. A successful private replay alone cannot improve gameplay FPS or establish a safe pre-transform key.
4. **Retired experiments.** The Test 35 path disables the direct vertex and conditional trials, avoids building their extra pipelines and drops their redundant comparison reports. Both arms retain the Test 32 compiler and the later upload-cache fixes. Older patches remain available for the sequential build. An invalidated GPU predecessor no longer discards valid input samples from other programs.
5. **Timing.** The manual diagnostic runs all six possible orders of Reference, Compute and Combined in six 30-second blocks. Native mode counters must cover over 75% of each ten-second window for classification. Only complete three-mode blocks contribute to the paired report. Compute savings require observed holds. Combined savings also require omitted shadow draws. Results include transitions. Positive median savings favor the experiment. Separate clean drives are the confirmation step if the diagnostic shows a repeatable improvement.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52264888585) passed 3,636 tests with zero failures and 79 ignored. Tests cover balanced rotation, expiry and cancellation, image target reuse, shadow selection, archive integrity and an indexed depth draw on WARP. The [shader check](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52264888465), [cache checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52265965817) and [Windows reporting tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52265965747) passed. The [candidate manifest](../dev/test35/build.json) records the package and binary hashes. Actual refresh rates, visual impact, geometry matches and frame-time changes still require hardware measurement.

## Test 35 driving results

The native 1920 × 1080 diagnostic alternated full effects, reduced update frequency and reduced frequency plus selective shadow omission. The driver reported **intermittent green lighting on cars and no meaningful improvement**. The recording does not identify the exact frame or shader responsible. This rules out promoting the experiment even if individual blocks were faster.

| Three-minute observation | Result |
|---|---:|
| Presented frame intervals | 2,120 |
| Mean frame time and FPS | 84.83 ms and 11.79 FPS |
| P99 and worst interval | 108.07 ms and 438.21 ms |
| Compute, sampled on 2,026 frames | 37.33 ms |
| Mesh compute and raster | 7.40 ms and 12.79 ms |
| Other draws | 13.68 ms |
| Minimum reported local budget margin | 566 MiB |

The workload check counted 520,073 intentionally omitted shadow submissions and marked the segment for review. The harness now recognizes only the exact matching Test 35 experiment counters. Every Test 36 mode still treats skipped shadows as a failure. In the five usable 30-second blocks the median paired differences against full effects were about 4.18 ms for Compute and 7.44 ms for Combined. Adding the shadow cut to Compute had a paired median of only 0.61 ms. These are three separate paired medians. The drive rotated modes and had no clean confirmation. Traffic, frame order, and missing work limit the comparison.

Single-group samples averaged about 40 live triangles out of 128 slots. Empty slots can be interleaved with valid triangles. Across the second Test 34 launch and Test 35, 605 of 1,325 narrow observations had matching topology and attribute fingerprints, with just eight complete fingerprint matches. Wide observations had six partial candidates out of 5,937 and zero complete matches. Those fingerprints cannot authorize a replay. Matching the exact bytes from a prior launch is stronger evidence, but the post-transform match still comes after the live work.

## Test 36 implementation

[Windows guide](../dev/test36/README.md) · [Runtime changes](../dev/test36/runtime.patch) · [Target inventory](../dev/test36/targets.csv) · [GPU cost report](../dev/test36/Costs.ps1) · [Clean comparison](../dev/test36/Comparison.ps1)

**Objective.** Save at least 10 ms of real frame time during driving. Identify enough remaining work to investigate another 10 ms. This test keeps native 1920 × 1080, the existing texture settings, lighting updates and all shadow submissions. The runtime removes Test 35's rotating effect and shadow cuts. Neither arm uses the unproductive direct vertex or conditional replay trials.

The review covered 52 available archives with 54 manual segments from Tests 20–35, plus earlier development records. The last three full-rate diagnostic means in Test 34 were 89.31, 88.32 and 94.22 ms. Test 35 mixed different workloads, so use the new clean control as the baseline. Across 11 diagnostics from Tests 30–34, 96 selected compute programs accounted for about 32.16 ms per frame out of 40.44 ms in general compute. The highest costs were 7.31 ms for `39f0`, 2.98 ms for `8bbc` and 1.51 ms for `df11`. The existing replacement contract for `2dc3` remains separate. Its roughly 1.30 ms warrants measurement before changing that interface.

The 64 pixel identifiers were ranked against 21,536 frames in the same 11 driving segments. Their ordinary draw and mesh raster spans covered about 10.01 and 8.63 ms per frame respectively. These spans include vertex, visibility, depth, bandwidth and other work. They are an upper bound on the work touched by pixel changes. Program medians in the target inventory count only segments where the program appeared. Historical rankings do not measure savings.

1. **Compute translation.** The compiler tracks known integer bits, proves carry and branch conditions, folds address arithmetic, and can reuse scalar calculations across blocks when the first evaluation reaches every path. Eligible duplicate reads require matching resource identities and operands, with invalidation around side effects. These changes target the cost of executing the same work each frame. They preserve the original atomic operations, output bindings and floating-point rules.
2. **Pixel translation.** Apply a narrower set of local integer simplifications within a block. Keep the derivative and sampling paths intact. Compare translated shader metadata against the original, validate changed DXIL and fall back to the original on failure. Cache the candidate separately. Compiler reports distinguish changes, identical results and fallbacks. Not every target will be present, eligible or faster.
3. **Indexed rasterization.** A new grouped index writer calculates where the last live face ends in the final group. It shortens the submitted index count only past that boundary. Earlier groups, interior holes, primitive order and surviving indices remain unchanged. The R16 and R32 paths support the new command layout together with preparation and execution. Incompatible paths keep the full count. GPU samples report planned and submitted indices separately.
4. **Local geometry.** Try placing the verified read-only index bank and directory in device-local memory during setup. Limit the allocation to 26 MiB and require at least 2 GiB of budget margin after allocation at that time. Use the upload path otherwise. This cannot reserve 2 GiB for the rest of the drive. The diagnostic distinguishes topology, positions and other attributes by comparing prior private geometry records. A private depth draw does not replace a live mesh dispatch. No unverified world objects are substituted.
5. **Measurement.** The direct queue now samples shader invocations from direct and indirect compute commands, including count gates. Results retire with GPU fences. Targeted and survey sampling have different periods and a 6,144-row limit. The cost report joins manual GPU windows to native phase timestamps and exact frame counts. It ranks general compute, ordinary draws, mesh compute, mesh raster and selected support passes. It keeps the partial observations separate from the hypothetical cost reductions.
6. **Preparation and comparison.** Reuse SharedCache, prior geometry and driver history. The first compatible revision change selects the recorded compiler targets plus changed and new entries. Failed preparation keeps the old cursor. Matching clean runs use the same runtime and geometry identities and compare up to 18 corresponding ten-second windows within 10% mesh demand. Positive values measure control time minus candidate time. Review the raw averages, P99, visual quality and number of matches together.

The [native Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52273003418) recorded 3,648 passed tests, zero failures and 79 ignored. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52273003373), [cache checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52274595860) and [Windows launcher and report checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52274796832) passed. **Hardware measurements are pending.** A 25% reduction across 40 ms would equal 10 ms if the entire reduction reached the critical path. The next targets should come from expensive remaining spans with evidence of redundant work, repeated resource reads, excess invocations or poor index utilization.

## Test 36 driving results

Three 180-second manual drives ran at native 1920 × 1080 on the RX 5500 XT 8 GB. Test 36 showed essentially identical average performance in the clean arms. The driver reported more consistent stretches near 80–90 ms. Those figures are frame times.

| Drive | Mean frame time | FPS | P95 | P99 | Longest frame | GPU busy |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic candidate | 87.1755 ms | 11.47 | 102.29 ms | 108.40 ms | 622.97 ms | 98.87% |
| Clean candidate | 87.9190 ms | 11.37 | 102.84 ms | 110.66 ms | 126.69 ms | 99.14% |
| Clean control | 87.9093 ms | 11.38 | 102.82 ms | 108.73 ms | 187.46 ms | 99.21% |

The candidate took 0.0097 ms longer per frame on the full clean drive. Ten of 18 windows met the demand match. In those windows control minus candidate averaged −0.6911 ms with a −1.71 ms median. Four favored the candidate. The longest single frame improved but the 10 ms goal was missed. The [diagnostic summary](../dev/test37/reference.csv) records 40.46 ms of general compute, about 6.15 ms of mesh compute and 2.98 ms of compaction. Timed regions are workload evidence and may overlap. Removing one stage cannot be credited with every dependent pass.

The diagnostic saw 1,319 older records, 1,347 additions and nine exact matches across the session. The exact matches preceded the manual drive. One match was drawn to a private depth target. No verified in-scene full geometry skip followed from that test. The prior 72-byte limit excluded 5,628 of 6,985 single-group observations in the session counters.

A retrospective comparison of the Test 36 manual drive with the available Test 30–35 diagnostics identified 1,681 single-group indirect observations in the proposed layout range. Of those, 1,543 had recurring shapes, 70 had matching non-position attribute fingerprints and zero had matching full live bodies. These are screening counts. They do not establish cache residency or object identity. The expensive pair `45f081396c2c59ba` / `59b1ba494f18c894` had 538 observations, two topology fingerprints and 538 different attribute fingerprints. Its whole measured pair cost was 2.23949 ms, including only 0.44784 ms of mesh compute. It cannot be called a road on that evidence.

## Test 37 implementation

[Run instructions and report definitions](../dev/test37/README.md) · [Code changes](../dev/test37/runtime.patch)

1. **Stored geometry.** Test 37 keeps previous P35G records readable, checks the record length, layout, indices, referenced vertices and checksum, and adds an append-only local file for wider formats. A bounded device bank indexes full referenced vertex records plus R16 triangle lists. It gives priority to previously observed formats and limits any single pair. Learning is disabled in both clean modes.
2. **Live rendering.** Eligible one-group indirect draws validate the shader pair, exact indices and all referenced attribute words. An exact match selects both stored buffers. A position-only change uses the stored attributes and indices with current positions. Other draws retain their existing output. Unsupported primitive payloads and unknown formats cannot authorize a selection. A missing extended pipeline or signature falls back to ordinary drawing.
3. **Scope.** Validation still runs mesh expansion. The experiment measures the net result of selecting and consuming stored buffers, including validation overhead. A full stored draw is distinct from skipping mesh compute. Inputs still need a stable pre-transform identity and complete visibility and instance dependencies before a pre-dispatch skip is justified.
4. **Road evidence.** A local diagnostic reader projects newly stored triangles onto a 5 × 5 lower-center grid. It rejects degenerate and out-of-range positions and ranks coverage with changing perspective. For prior Test 37 drives it checks the full triangle order, layout and non-position data of recurring projected candidates, counting each distinct set once. It cannot prove the render pass, material or world identity. No heuristic authorizes a draw. Only per-pair counts leave the cache.
5. **Compute and input evidence.** The two targeted Wave32 programs `39f0e9aeb156a61c` and `8bbcbda6008eaa37` consumed 7.14 and 3.01 ms respectively in the previous diagnostic. The compiler tests reusable reads, component forwarding and address simplifications under conservative guards. Both clean modes keep these changes. The source study tracks larger descriptor views, root context and changing 16-byte blocks. A separate report looks for persistent vertex attributes.
6. **Measurement.** Both clean modes sample eligible indirect arguments after GPU completion. Diagnostic payload checks are counted separately. Window comparisons require positive activity, matching immutable snapshots, a complete manual interval and comparable mesh demand. The candidate and control differ in stored geometry selection. A separate comparison is needed to isolate the compiler changes.
7. **Preparation.** The shared cache retains compatible shader files and pipeline history. Revision C37 refreshes the selected compiler targets and any changed entries. The test reports distinguish preparation from runtime selection. Raw vertex data, index data, GPU addresses and game files stay local.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52292241350) produced the [pinned Test 37 package](../dev/test37/build.json). Native test summaries reported 3,663 passed, zero failed and 79 ignored. Windows software rendering exercised the stored buffer selection, position change and attribute mismatch paths on synthetic data. A repeat drive on RDNA1 is still needed to verify real matches, visual quality and net frame time.

## Test 37 driving results

On December 28, 2026 four RX 5500 XT recordings of build `44870b6cbb33` completed a three-minute manual drive at native 1920 × 1080. The Test 37 runtime printed a stale Test 36 label for the initial resolution query. The raw records show one native size throughout. Test 38 recognizes the earlier marker only under a restricted check for that specific build and corrects the new runtime label.

| Manual drive | FPS | Mean ms | P99 ms | Frames ≥100 ms | Minimum VRAM margin in MiB | Sampled complete draws | Sampled attribute draws |
|---|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 11.55 | 86.60 | 106.14 | 138 | 474.7 | 3 | 629 |
| Diagnostic 2 | 11.35 | 88.09 | 108.68 | 269 | 470.5 | 6* | 308* |
| Clean candidate | 11.68 | 85.65 | 107.97 | 163 | 498.3 | 12 | 817 |
| Clean control | 11.53 | 86.71 | 105.67 | 154 | 544.9 | Disabled | Disabled |

\* The second diagnostic reached its cap of 180,000 command samples about 71 seconds into the manual drive. The frame recording continued. Missing command evidence in later windows cannot be counted as zero activity.

Both clean recordings used snapshot `83edf6b005b366b7`. The candidate averaged 1.06 ms faster over the full route but won only five of eleven comparable ten-second windows. The median matched window was 0.08 ms slower and the candidate had more long frames. That leaves the gain unconfirmed. The candidate had 24,042 nonempty command samples. All twelve complete stored draws used the same shader pair and 84 indices. Another 817 reused attributes with live positions and 23,213 used live geometry. Expansion still ran for validation on every path. No measurement identified a road or established the percentage of the world covered.

General compute averaged 40.19 and 40.58 ms per timed main-queue frame. In the [second diagnostic](../dev/test38/reference.csv), the main queue averaged 87.87 ms across 1,954 timed frames. Mesh work occupied 25.32 ms, including 7.81 ms of expansion, 3.58 ms of compaction, 1.14 ms of preparation and 12.80 ms of rasterization. Other draws used 12.86 ms, the ambient layer 1.62 ms and command-list gaps 4.24 ms. The two leading compute programs, `39f0e9aeb156a61c` and `8bbcbda6008eaa37`, averaged 6.87 and 2.99 ms. Their sampled group counts were respectively stable and variable. A fixed count does not establish fixed inputs or a reusable output.

## Test 38 implementation

[Driving guide](../dev/test38/README.md) · [Renderer changes](../dev/test38/runtime.patch) · [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52307741769) · [Package identity](../dev/test38/build.json)

- **Compute and frame timing.** Diagnostic mode records direct and indirect dispatch totals by program, variant and queue. It combines timed spans with sampled resource views, writes, overwrites and potential consumers. It reports unresolved inputs, zero work, incomplete intervals, program costs and candidate experiments. Calibrated GPU list times and CPU submission events are compared with Present intervals. The reports separate concurrent activity from elapsed time, track unassigned intervals and group typical frames, the slowest 1% and frames lasting at least 100 ms. Resource overlap alone cannot identify a critical dependency. Hardware occupancy, individual copy durations and the cause of every queue wait remain unknown.
- **Early selection.** An input journal records eligible immutable observations and their validated vertex and index output. Distinct observations must agree before a later launch can select a resident entry. The GPU checks the original one-group argument before excluding that work from expansion and compaction and issuing an indexed draw. Mismatches and unsupported cases retain live rendering. A separate live direct-vertex trial can also avoid expansion. Command receipts, independent audits, ordinary stored draws and attribute reuse have separate counters.
- **Road investigation.** Patrick builds local indexed planar surfaces, checks edges and winding, and tests repeated observations against fresh projected anchors. This can find recurring surfaces across views. Source identity, instance transforms, material, visibility and detail level are still needed to authorize a general road replacement. Surface rankings cannot enable rendering. Generated geometry and source bytes stay in SharedCache.
- **Testing.** The diagnostic captures more of the route by spacing out detailed command samples and increasing the row limit. Two clean runs hold the compute settings and cache snapshot fixed. Their difference measures the combined rendering path, including its overhead. Use active GPU samples, visual checks and repeated paired timings before claiming a performance improvement. The following section records the first four drives.

The Windows build at `339ad90983ab` passed 3,667 native tests with zero failures and 79 ignored. The software GPU checks exercised mixed indirect counts, stored buffer selection and ordinary fallback. Separate tests checked conflicting inputs, distinct retirements, shared attribute hashes, program counts and resource overlap. The pinned download includes the renderer and AMD helper. This is a prerelease testing package.

## Test 38 driving results

All four manually marked drives lasted three minutes at native 1920 × 1080. The RX 5500 XT has 8 GB of VRAM. The diagnostic captures include extra GPU probes. The clean captures provide the performance comparison.

| Drive | FPS | Mean ms | P99 ms | Peak ms | Frames ≥100 ms | Sampled direct skips | Sampled stored skips |
|---|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 11.44 | 87.43 | 109.57 | 122.79 | 230 | 138 | 0 |
| Diagnostic 2 | 11.57 | 86.45 | 108.61 | 132.03 | 176 | 165 | 0 |
| Clean candidate | 11.58 | 86.36 | 109.89 | 165.89 | 175 | 193 | 0 |
| Clean control | 11.45 | 87.31 | 108.43 | 158.28 | 185 | 0 | 0 |

The clean candidate was faster by 0.94 ms across the drive. Of 18 ten-second windows, 13 had mesh demand within 10% of the control. The candidate won six. Its matched mean was 0.71 ms faster and its matched median 0.13 ms slower. Minimum reported local memory headroom was 461 MiB versus 562 MiB. This pair provides little evidence of a repeatable performance gain. Both arms used the same compute compiler. The driver observed smoother travel away from the dense starting area.

The local bank held 2,048 entries. The clean candidate sampled one complete reuse after expansion and 177 attribute reuses. None qualified as an early stored skip. Direct vertex work did avoid expansion in sampled commands. The discovery runs saw 9,200 new records, including 28 and 9 perspective candidates. Neither drive confirmed a repeated perspective candidate. A costly mesh and pixel pair beginning with 45f0 and 59b1 generated 6,614 charts over both drives and retained zero in the old priority scheme.

Eight compute programs together occupied 15.27 and 15.07 ms per timed frame on the main queue in the diagnostics. This is their measured cost, and only part of that work can be eliminated. Ordinary draws and mesh passes also contributed to the gap between fast and slow windows. Three clean intervals exceeded 150 ms. Each coincided with about 59–69 ms of CPU texture submission time. Overlap and queueing prevent direct subtraction of those CPU durations from frame time.

## Test 39 implementation

[Driving guide](../dev/test39/README.md) · [Native changes](../dev/test39/runtime.patch) · [Package identity](../dev/test39/build.json)

- **Patrick Compute** targets eight programs selected from both Test 38 drives. The emitter simplifies integer address calculations and proven branch conditions, resolves known constant buffer columns and narrows eligible read masks after checking which values are used. A candidate must preserve the shader interface and changed bodies must validate. Failed attempts fall back to the prior path. Candidate and reference cache keys remain separate. A verified Test 38 history selects these eight programs plus new or changed records for replay.
- **Patrick Render** admits five more mesh families to the guarded direct vertex trial. Eligible grouped commands can use a 20-word setup instead of 36 when no stored entry can be selected. The stored attribute path copies full vectors and keeps a scalar tail. Existing binding, resource, side effect and live dispatch checks remain in force. Ordinary draw batches now have a separate cost breakdown by pixel program.
- **Patrick Assets** compares two proposed sets of input descriptors with later observed GPU output. It records unchanged results, changes confined to positions, changes to attributes and changes in topology. The local surface store prioritizes perspective matches and the expensive 45f0/59b1 pair. An attribute index searches before the bounded topology scan. The limit rises to 16,384 charts under the existing 16 MiB cap. Projected motion and input agreement rank candidates. Neither authorizes a road replacement.
- **Texture streaming** retains one reference per distinct upload resource and reuses the ordered operation list for upload-only batches with all destinations already in the copy destination state. Diagnostic timing separates ten CPU stages. Both clean runs report aligned long frames and upload spikes.
- **Performance comparison** holds geometry, lighting, shadows, streaming and full rendering resolution constant across clean drives. It checks selected shader identities by program and variant, compares the same snapshot, and reports matched and full-drive results separately. The report now takes tail metrics from the complete interval when the frame summary has several rows. These two drives measure the incremental compute change. They cannot isolate the cost of the rendering or streaming changes common to both.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52326768077) at `8a581db3dc03` passed 3,678 native tests with zero failures and 79 ignored. The archive, runtime and AMD helper have separate SHA-256 checks. The native checks cover shader validation, cache separation, upload ordering and replay guards. Driving frame time, headroom, visibility and replay coverage still need measurements on the RX 5500 XT.

## Test 39 driving results

[Driving procedure](../dev/test39/README.md) · [Build](../dev/test39/build.json)

All four primary manual captures used the RX 5500 XT at native 1920 × 1080. FPS comes from the measured Present intervals over the three-minute drive. P99 is the frame duration that 99% of intervals met or beat. The last two columns count sampled commands, so they do not measure the fraction of the map rendered locally.

| Dec 28 drive | FPS | Mean ms | P99 ms | Peak ms | Frames ≥100 ms | Min VRAM headroom MiB | Direct vertex skips | Stored skips before expansion |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 11.21 | 89.17 | 109.06 | 115.14 | 299 | 592.9 | 2,700 | 0 |
| Diagnostic 2 | 11.16 | 89.58 | 113.54 | 126.59 | 303 | 483.0 | 2,569 | 0 |
| Clean candidate | 11.12 | 89.90 | 118.24 | 132.73 | 397 | 593.2 | 2,822 | 0 |
| Clean control | 11.36 | 88.03 | 110.11 | 121.43 | 238 | 560.5 | 2,858 | 0 |

The Test 39 compute change lost 1.87 ms per frame across the clean pair. A separate comparison of the first manual segments found nine of 18 ten-second windows within 10% mesh demand. Three favored the candidate. The candidate took 2.28 ms longer on average and 1.37 ms longer at the median in those windows. One pair with varying traffic cannot establish a precise regression. The new emitter showed no repeatable advantage here.

### GPU timing

The second diagnostic covered 1,935 timed frames (96.32%). The main queue averaged 89.24 ms. Compute took 40.36 ms. The 26.37 ms mesh category included 7.83 ms of expansion, 14.08 ms of rasterization, 3.27 ms of compaction and 1.19 ms of preparation. Other draws took 13.26 ms, ambient work 1.60 ms and gaps 4.40 ms. Nested costs are already included in their parents.

Eight compute programs accounted for 15.34 and 15.29 ms per timed frame across the two diagnostics. The two largest in the second diagnostic were `39f0` (6.85 ms) and `8bbc` (3.20 ms). Both clean runs had selection records for seven targets. Six selected shader bodies differed including both of the largest. Program `1171` matched the reference. Program `34fb` had GPU timing but lacked comparable selection evidence. The first manual intervals contained 427,990 global barriers across 8,064 native presents. Counts alone cannot establish a timing benefit from removing barriers.

### Geometry and stalls

The two diagnostic drives added 4,070 and 2,762 surface study records, with 536 and 1,003 fresh anchor checks passing respectively. Neither drive confirmed a moving perspective match. The `45f0 / 59b1` pair kept its topology in 49 repeated comparisons, while vertex attributes changed in all 49. The two diagnostics recorded three and four complete reuses after expansion. The clean drives recorded zero complete reuses after expansion and 204 and 237 attribute reuses. Direct vertex skips bypassed expansion with live inputs. No command proved that an entire road was replayed from storage before expansion.

A second recording during the clean candidate launch averaged 8.40 FPS and peaked at 3,545 ms. Two workload windows were incomplete. The capture contained 169 pipeline builds and the six longest intervals overlapped pipeline work. Worker times overlap, so they cannot be summed into a frame-time estimate. The primary clean segments recorded zero builds. This extra recording prevented the previous single-record comparison from running automatically.

Of 52 intervals at least 150 ms long in the extra capture, 22 overlapped pipeline builds. Those 22 intervals accounted for 22.05 seconds of elapsed time. The longest showed 135 ms of GPU busy time and 3,346 ms of GPU wait in PresentMon. The workload windows reported 113 first cold uses, 57 skipped blobs, 5 denied admissions, 171 RAM shader misses, 341 shader cache hits and zero shader cache misses. A shader can already be translated while its pipeline still needs work. These counters warrant a pipeline investigation without establishing causation. No primary drive had a 150 ms interval.

## Test 40 implementation

[Driving guide](../dev/test40/README.md) · [Native changes](../dev/test40/runtime.patch) · [Package identity](../dev/test40/build.json) · [Timing reference](../dev/test40/reference.csv)

This prerelease uses the same renderer and geometry policy for both clean runs. Only the eight-program arithmetic experiment changes. Compare like-for-like route windows for that effect. Changes common to both runs need a separate comparison before assigning a frame-time saving.

### Patrick Compute

- The clean control selects the pre-Test 39 compiler. The candidate shares nearby zero comparisons within one block, discards proven redundant guards and simplifies eligible signed-zero min/max operations. A strict division can replace a compensated reciprocal sequence only after matching the operands, numerator scale flag, intermediate products and final correction. Exceptional-value handling remains in place.
- Candidate translations use their own cache identity. A changed shader must pass interface and DXIL checks before selection. On failure the renderer can use the established compiler. These checks do not prove identical rounding on the GPU. Report any flashing, unusual highlights or missing effects.
- For each target, distinguish compiler observations, runtime bytecode selection and GPU timings. A changed translation can be slower. An unchanged translation cannot establish an improvement from the proposed rewrite.

### Patrick Render and Assets

- Grouped indexing combines repeated root constant uploads. Clean runs omit three redundant writes covering 24 bytes in eligible draw headers. Diagnostic runs preserve the inspection fields. The compact path parallelizes the final primitive reduction. Global barriers remain in place with separate counters for the reasons they are required.
- Verified matches from diagnostics give existing geometry records priority on subsequent launches. The local hint journal is bounded to 65,536 rows (4.25 MiB) and 4,096 new hints per diagnostic. It contains record identities, match type and integrity data. It cannot authorize a draw. A damaged journal stops receiving writes. The launcher can keep one rejected copy and start fresh without changing the main geometry archive.
- The GPU bank remains capped at 2,048 entries. The residency report separates hints, uploads, observed attribute use, complete use after expansion and early stored draws. Each positive early count needs an admitted draw for that capture and shader pair. Only verified commands before mesh expansion count as stored bypasses.
- The diagnostic compares topology and individual attribute words across epochs. It separates changing descriptor sites, equal constants and equal values that vary across vertices. The data can identify reusable fields alongside current transforms. It cannot certify that a mesh is a road or that all its future inputs will be static. No new blanket road substitution is enabled.

### Cache and recording

SharedCache retains the compatible pipeline history, shader entries and geometry archive. Valid C37 and C39 histories can refresh the eight targets along with changed inputs, then save a C40 receipt. Test 40 can read verified Test 39 discovery history without overwriting it. Missing or damaged inputs still require repair.

The comparison accepts exactly one eligible clean route per launch and leaves incomplete extra captures in separate stall reports. Two eligible captures or duplicate identifiers prevent automatic pairing. Pipeline builds and shader misses are counted per window. Missing counts or concurrent pipeline builds prevent the comparison from crediting the compute trial with a 10 ms gain. The stall events include overlapping worker activity and PresentMon GPU busy and wait values when available.

### RDNA1 project review and credits

| Project | Decision |
|---|---|
| [Larp-Navi division](https://github.com/kazin1898/Larp-Navi/commit/0c055a06e530728dac4ae169c70015784b929928) and [legacy multiply](https://github.com/kazin1898/Larp-Navi/commit/c6b62cdb77ed401d95c13b3a62dc9c8517bd1d7e) | Adapted the arithmetic ideas with Patrick's pattern checks and per-program fallback. Retained buffer bounds checks. Upstream microbenchmarks do not predict drive FPS. |
| [Vodka Legacy and blazn56ace](https://github.com/cgz12345/vodka-legacy/commit/c409127498134fad0b97e8fd3bac5bde6ce9ca9d) | Adapted segmented shader lookup inputs, avoiding a temporary container copy. Regression tests compare the result with the historical input for both key formats. |
| [NoMesh LowSpec](https://github.com/sazory28/vodka-nomesh-lowspec/commit/88737c953b3f2ccf706ce1c56c895ea98718439f) | Reviewed mesh batching and synchronization. Patrick keeps ordering when predecessor writes could still feed a later draw. The new grouped preparation changes and barrier classification are Patrick implementations. |
| [LMScenova RX 5500 XT](https://github.com/jrdev95/LMScenova-Larp-RX5500XT/blob/main/README.en.md) | Reviewed pipeline lists and readiness limits. Retained local replay, full effects and draw coverage for this test. |
| [Vodka Legacy RDNA1](https://github.com/Fabrizio-Franco1405/Vodka-Legacy-RDNA1) and [larp-rdna1](https://github.com/ihateturtles41sigma/larp-rdna1) | Reviewed Linux defaults and AMD compatibility settings. Kept the Windows D3D12 baseline unchanged for the comparison. |

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52345233223) at `204ea0da081b` passed 3692 native tests with 79 ignored. The drive results on the RX 5500 XT remain to be measured.

## Test 40 driving results

RX 5500 XT 8 GB · native 1920 × 1080 · build `204ea0da081b` · December 28, 2026. Each result uses the three-minute manual drive. The automatic eight-minute recordings include startup and are excluded.

| Drive | Frames | FPS | Mean ms | P99 ms | Frames ≥100 ms | Early stored skips |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 2,056 | 11.43 | 87.48 | 108.73 | 229 | 0 |
| Diagnostic 2 | 2,029 | 11.28 | 88.67 | 110.29 | 266 | 0 |
| Clean candidate | 2,050 | 11.39 | 87.80 | 110.42 | 246 | 0 |
| Clean control | 2,011 | 11.18 | 89.47 | 111.89 | 329 | 0 |

Both clean runs used the same geometry snapshot. Five of seven compared compute programs changed. The candidate finished 1.67 ms faster overall and averaged 0.82 ms faster in 10 of 18 comparable windows, winning seven. One pipeline built in the control. The minimum remaining video memory budget was 634 MiB on the candidate and 570 MiB on the control. Traffic and the cold pipeline limit attribution.

The geometry archive had just 916 bytes available under its 320 MiB cap. Of 14,169 accepted one-group samples across the two diagnostic sessions, 29 matched existing records and 14,140 reached retention limits. No fresh record was saved. The separate topology store grew to 48,584 pages. Across four manual segments, 896 attribute uses and 12 complete records were observed after expansion. The earlier direct vertex path skipped expansion in 11,171 sampled commands. None of these counts verified an early stored replacement.

All 38,807,341 early offers in diagnostics encountered the resource-list and descriptor-table restrictions. No stable source identity was available for the 14,169 one-group samples. In the source study, the two-block combination at sites 16 and 40 repeated across epochs in 16 and 27 sets. Every recurring set kept its triangle shape, while no set consistently kept the full body. This motivated separate paths for exact inputs and for predicted triangle connectivity.

General compute occupied 40.21 and 40.22 ms per timed main-queue frame. Expansion occupied 7.38 and 7.66 ms, preparation and compaction 4.31 and 4.40 ms, and mesh rasterization 13.49 and 14.16 ms. Among 43 and 44 possible main-queue writers of mesh inputs or arguments, 30 had non-mesh readers on each drive. The whole writer programs cost 1.55 and 1.63 ms respectively. Sampled dependencies did not link the expensive `39f0` and `8bbc` programs directly to these meshes. None of these figures establishes removable general compute time.

## Test 41 implementation

[Driving instructions](../dev/test41/README.md) · [Native changes](../dev/test41/runtime.patch) · [Package identity](../dev/test41/build.json)

The development priorities are 60% full static geometry generation, 20% general compute and 20% cache, validation and other work. Defer a broader compute rebuild while measuring the cost of substituting real draw inputs. Both clean profiles retain Test 40 candidate arithmetic, full effects, native resolution and the same geometry bank.

### Patrick Assets and Render

- Diagnostic launches can compact the full observation archive. Validate and stage retained records, favor verified and frequently used data, reserve room for future observations and rebase valid surface offsets. Failures leave an explicit deferred or unavailable state. Clean drives use an immutable snapshot.
- Resolve a bounded subset of read-only descriptor lists and root views. Private snapshots and canonical constants establish content identity. Unsupported or mutable data stay live. The exact path also requires agreement across independent observations, the same build and layout, a resident vertex and index record and an original unclipped group count of one. A successful selection writes an indexed command and removes the original expansion from the grouped work list.
- Test all five mesh families with late complete matches for the bounded source path. Two low-cost families (`4131` and `bd8e`) accounted for seven of the twelve late samples, so they receive dedicated exact-input attempts in addition to the 35 template families. The full source search covers 37 families. The argument readback prioritizes a selected stored offer, retaining the 32-readback limit per command list. Other draws keep their prior sampling cadence. Samples are intentionally biased toward these opportunities, so the hit ratio cannot estimate the percentage of the world replaced.
- Generate up to 2,048 local index templates of 1,536 bytes each. A source hint can prioritize a template. Conflicting hints lose their mapping. The vertex shader recomputes the current primitive and checks the predicted lanes, preserving live attributes and culling. This path still has vertex work and cannot prove an entire stored object. The original nine families and 26 additional candidates account for 3.27 and 3.31 ms of pair-attributed expansion on the two previous drives. Those figures include all uses of the timed pairs, including draws that cannot qualify.
- The full replay counter requires agreement between a nonempty retired command, the corresponding bank draw and the stored selection, with matching time, shader pair and index count. Keep independent audits, later matches, indexed predictions and live vertex draws separate. Missing or contradictory evidence stays inconclusive.
- Connect recurring projected surfaces to the same pair's input rejection sites and sampled selections. A shared pair can cover many objects. Confirming visible roads, extracting general object-space geometry and eliminating independent compute producers remain open work.

### Compute and validation

The dependency report deduplicates candidate writers per queue, records other consumers and separates unresolved binding evidence. Keep unproven general compute work enabled. Clean comparisons require compatible snapshots and settings. Report matched 10-second intervals within 10% of control mesh demand and retain full-route means. A warm comparison needs at least nine matched intervals and matching compute selections. The combined delta includes template selection, lookups and validation. Scoring a stored replay also requires an early stored command in a matched interval.

### RDNA1 references

- [Larp-Navi mesh emulation](https://github.com/kazin1898/Larp-Navi/blob/f7912d02cf36eab9bb2606d9777ccef5782d343b/crates/larp-gpu/src/mesh_emu.rs) informed the review of fast paths, batching and arena sizing. Retain bounded memory on the 8 GB target.
- [LumeGX mesh records](https://github.com/gabztoo/LumeGX-RDNA1/blob/4575040541baa717f51a892ee1c7875b045b5ab6/crates/larp-gpu/src/meshrecords.rs) provided a comparison for grouped indirect execution and scratch storage. Transient GPU records alone cannot validate cross-launch reuse.
- [VIctory RDNA1 Hybrid](https://github.com/frojo2211-ctrl/VIctory-RDNA1-Hybrid/blob/f8297c2fef85424bc4bb9d939188932514dfd221/crates/victory-gpu/src/host/sync_repro.rs) provided a reference for isolated compute and graphics validation. Patrick's own D3D12 WARP test feeds a synthetic stored triangle into the production argument preparation shader and checks pipeline statistics and depth samples.
- [Vodka Legacy](https://github.com/cgz12345/vodka-legacy) provided background on resource lifetime, indirect arguments and workload sizing. Keep the original dispatch count and reject clipped inputs. No third-party mesh engine or game assets were imported for this test.

### Validation and next step

The [Windows build and tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52443889491) at `5fec1cc0474d` recorded 3,700 passes, zero failures and 79 ignored. This includes the two early scanner checks. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52443889481) and [reporting tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52442807869) passed. On D3D12 WARP, a synthetic stored triangle produced positive depth coverage, one input primitive and zero marker compute invocations. Empty inputs produced no draw. Multi-group and clipped inputs retained their expansion work. This checks the GPU selection and drawing mechanism with a known valid offer. Gameplay qualification, road identity and frame-time savings require separate measurements.

Test 41 freezes its active bank at launch. Same-session reuse is a follow-up goal. Discover candidates from draw inputs, verify them off the rendering thread, upload a new batch and publish it after the copy fence completes. Retain older buffers until the last draw retires. Recheck object identity, transform, pass, material and detail level before substitution. Keep the across-launch store as the durable source. Identify any upstream producer with no remaining consumers before testing its removal separately.

## Test 41 driving results

December 28, 2026. Four three-minute manual captures from the RX 5500 XT. Each launch loaded 2,048 geometry rows and had zero qualified early replay keys. A stale Test 40 sizing label prevented automatic timing approval. All observed size pairs were 1920 × 1080 to 1920 × 1080. Treat these as descriptive readings.

| Drive | FPS | Mean ms | P99 ms | Indexed with live attributes | Late full matches | Early stored draws |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 11.24 | 88.9517 | 110.39 | 3,742 | 1 | 0 |
| Diagnostic 2 | 11.29 | 88.5692 | 111.74 | 3,525 | 3 | 0 |
| Clean candidate | 11.35 | 88.1085 | 107.88 | 4,268 | 2 | 0 |
| Clean control | 11.34 | 88.1526 | 109.54 | 0 | 2 | 0 |

Indexing used live attributes on 11,535 sampled commands. The eight complete late matches came after expansion. No recovered frame time can be assigned to full replay. The two clean means differed by 0.0441 ms. The control also had a 1,255.6 ms present interval on frame 7,581 during a pipeline build. Two overlapping waits describe the same stall. The key was already on the priority list.

The two diagnostic reports contained 32 road-like surface candidates. Six were in the original input probe families. Shader pairs can be shared by several objects, and camera movement can change positions without changing connectivity. Recovering static geometry requires separating these effects. The second diagnostic measured 6.7868 ms per frame for compute program `39f0` and about 3.13 ms for `8bbc`. Across both captures, 452 same-list mesh overlaps involved arguments and 21 involved ordinary data. These observations alone do not show that replay can eliminate either program.

## Test 42 implementation

December 29, 2026. [Test guide](../dev/test42/README.md) · [Native changes](../dev/test42/runtime.patch) · [Comparison](../dev/test42/Comparison.ps1)

- Patrick Assets feeds up to 24 prioritized surface pairs into the next input survey. The survey measures changes in perspective, positions and attributes across visits. Exact input, CPU-only, slot and root matches remain separate. The local history records conflicts.
- Patrick Render checks bounded raw buffer views and private descriptor tables. It can bind an archived page after a full byte comparison. It can also promote a resident geometry row during a diagnostic after matching observations from distinct visits. Missing, mutable, GPU-owned or conflicting inputs keep the live fallback. New uploads enter the geometry bank at launch.
- For selected diagnostic draws the GPU reports the indirect arguments, passed samples and timestamps. A verified local record can produce a green projection outside the ZIP. It shows the submitted shape before occlusion. The command report reconciles the stored selection, suppressed expansion and corresponding bank draw independently.
- Clean drives share indexing, the replay bank, input pages, lighting and compute settings. Only the early stored path changes. The timing report checks compatible snapshots and compute selections, native sizing, pipeline activity and matched workloads. Test 42 identifies itself on the first sizing query.
- Patrick Compute distinguishes argument dependencies from data reads, other consumers and overwritten ranges. It records which resource and queue facts are still needed before removing work. A pipeline report tracks recurrence of the Test 41 stall and separates worker time from frame waits.
- Preparation preserves the shader receipt version and incremental cache. Confirmed replacements retire old shaders and layouts. The additional maintenance pass runs on the warm return as well. Ownership checks protect valid histories, active discoveries, locked files and incomplete migrations.

The [Windows native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52456081188) at `35a473b59323` logged 3,707 passes, zero failures and 79 ignored across the test invocations. The [shader compile check](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52456081190) also passed. The WARP test draws a synthetic triangle with the original expansion suppressed. Performance, road coverage and visibility in gameplay still require the four hardware captures.

## Test 42 driving results

December 29, 2026. All four three-minute manual captures verified native 1920 × 1080 on the RX 5500 XT. Patrick recorded **zero early full mesh bypasses**. The five complete geometry matches occurred after expansion.

| Drive | FPS | Mean ms | P99 ms | Minimum native VRAM headroom (MiB) | Sampled indexed draws with live attributes | Late full matches |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic 1 | 11.11 | 90.0457 | 111.67 | 437.7 | 3,680 | 0 |
| Diagnostic 2 | 11.05 | 90.4665 | 110.11 | 441.7 | 3,444 | 2 |
| Clean candidate | 11.47 | 87.1593 | 109.97 | 500.6 | 3,843 | 2 |
| Clean control | 11.15 | 89.7061 | 117.64 | 452.2 | 4,205 | 1 |

The candidate averaged 2.5468 ms less per frame. Both clean drives loaded the same 2,048 geometry rows and selected identical compute code for seven comparable variants. Only six of eighteen workload windows matched. The candidate built one pipeline, and the control reported hybrid placement enabled in just 49% of samples. The comparison cannot establish a replay speedup. Headroom uses the minimum local budget minus local usage in each manual interval of `native.csv`.

The second diagnostic reopened the first drive's surface archive. Of 214 prior-launch CPU input matches, 179 matched shape, 14 also matched attributes and none matched positions. Eighteen sampled draws using stored attributes passed depth testing with live positions. No full stored draw qualified for a highlight. The 85 projected surface candidates remain unconfirmed as roads.

All 53,811 exact-input checks failed to produce a complete key. Table verification accounted for 25,617 failures. The `ff2a/3084` shader pair produced 15 of the 18 depth-passing attribute draws and repeatedly reported `UnknownRoot` at slot 1, word 0. Prioritize sampler and table validation there. The `f526/61d4` pair accounted for 68 surface candidates and needs GPU-side input verification at slot 1, word 8.

## Test 43 · Verify inputs before mesh expansion

December 29, 2026. The [two-drive test](../dev/test43/README.md) keeps the Patrick Unified renderer, native 1920 × 1080, full effects and the compatible shader cache. Run one Diagnostic drive, then one Clean drive. Both enable replay.

- **Patrick Render** includes the ordered immutable sampler state in the input identity. For persistent tables it verifies the active heap, list, generation and descriptor records around each copy. Sparse lists may address up to 16,384 entries with at most 128 selected views. The two priority families get more chances within the existing 2 MiB budget.
- **Patrick Assets** gets two extra readback slots per sampled list for closed indirect draws. During the manual segment, a separate budget prevents startup samples from consuming those slots. Single observations can prioritize a row for residency. A replay still requires distinct matching observations of the complete output, the corresponding bank record and a live single-group command.
- **GPU inputs** now cover direct singletons alongside indirect samples. The diagnostic compares entire views and records which words changed on recurring shapes. The 67 paired Test 42 samples at word 8 for `f526/61d4` all had distinct live bodies. Those probes remain observational.
- **Evidence** distinguishes verified inputs, offers, confirmed skips and passing depth samples. The readiness summary checks the time window and reconciles the command gate with the stored draw reports. A missing report cannot count as a zero or a successful bypass. A projected surface remains a candidate until independently identified.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52465754557) at `9617da429315` recorded 3,715 passes, 0 failures and 79 ignored across the native test invocations. All eight new Test 43 checks passed. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52465754472), [cache checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52466198421) and [isolated Windows checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52466479083) passed. These checks use synthetic inputs. The first hardware captures will determine whether the new path skips expansion on this route.

## Test 43 driving results

December 29, 2026. The RX 5500 XT completed both manual three-minute drives at native 1920 × 1080. Both used the candidate renderer.

| Drive | Average FPS | Mean frame time | P99 frame time | Input checks | Complete keys | Full stored skips | Indexed draws with live attributes |
|---|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 11.03 | 90.6443 ms | 114.44 ms | 25,151 | 0 | 0 | 3,368 |
| Clean | 11.25 | 88.8986 ms | 111.47 ms | 25,567 | 0 | 0 | 3,460 |

The input checks stopped at descriptor tables 44,919 times and guarded inputs 5,799 times. The independent diagnostic sample of 60 failure records contained 42 non-raw views, 11 device-only inputs, five moved tables and two shifted buffers. These examples guided the next implementation. The sampling policy does not establish the distribution across all draws.

The diagnostic CPU input archive opened with 24 bytes free out of 192 MiB. It accepted zero new payload bytes and recorded 807 targeted capacity failures. The wider session manifest recorded 9,430 full-view events. The two counters overlap. Geometry rotation reclaimed 95,168,152 bytes in a separate archive. The 96 candidate surface charts do not establish road identity.

GPU timestamps covered 1,908 frames in 33 windows. Main-queue work averaged 90.473 ms, including 40.4327 ms of general compute and 27.6553 ms of mesh work. Mesh expansion accounted for 8.1436 ms within the mesh category. The compute programs starting with `39f0` and `8bbc` took about 6.92 and 3.05 ms per timed frame. Neither cost is a demonstrated saving. Both profiles had replay enabled, so their timing difference cannot isolate a replay effect.

## Test 44 implementation

[Run two drives](../dev/test44/README.md) on the prerelease branch. This experiment keeps native 1080p, existing lighting and the permanent SharedCache. It tests whether an exact input can select an already resident indexed draw before mesh expansion.

- Validate eligible typed and structured buffer views, including their bounds, offsets and layout. Keep immutable views separate from incomplete hints. Give `7eef`, `4438`, `674b` and `f526` independent verification and observation budgets.
- Compact the CPU input archive under pressure, verify a staged replacement and preserve retained record IDs. On CPU rollover, Test 44 upgrades that archive to SRV2. Older Test 43 readers skip the upgraded CPU archive and input atlas. The GPU input archive keeps its existing format.
- Require two independent observations of the same complete vertex and index record and reject conflicts. For an eligible one-group direct draw, bind the immutable geometry, skip both expansion and index generation, and use the existing raster pass. Independently verify a bounded sample after queue completion. Draw a local green projection for a depth-passing direct receipt only when its unique geometry record and draw layout also match.
- Investigate changing vertex positions with translation, both matrix conventions and a fitted transform evaluated on later observations. No inferred transform can authorize a draw. Keep direct receipts, indirect receipts and surface candidates separate.
- Track whether 14 previously unresolved image binding sites recur in the two expensive main-queue programs. Subtract root constants from the view denominator. Keep both dispatches live while resource lifetimes and consumers remain uncertain.

The [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52473143522) at `7a3f872ef305` recorded 3,726 passes, 0 failures and 79 ignored across the native test summaries. The [manifest](../dev/test44/build.json) pins the package, renderer and sensor helper. A hardware drive is still required to measure actual replay and performance.

## Test 44 driving results

Two completed three-minute manual captures on December 29, 2026. Both used the same candidate at native 1920 × 1080 with full effects.

| Drive | Average FPS | Mean ms | P99 ms | Peak ms | 1% low FPS | Min VRAM headroom |
|---|---:|---:|---:|---:|---:|---:|
| Diagnostic | 10.89 | 91.79 | 114.17 | 123.14 | 8.54 | 414 MiB |
| Clean | 11.43 | 87.49 | 107.18 | 120.56 | 9.02 | 480 MiB |

Clean averaged 1.41 ms below Test 43's 88.90 ms. One drive per build cannot establish a repeatable gain. Both profiles enabled the same rendering changes.

| Input verification | Diagnostic | Clean |
|---|---:|---:|
| Attempts | 46,705 | 49,254 |
| Blocked by descriptor table | 34,034 | 35,394 |
| Blocked by ownership or another guard | 12,671 | 13,860 |
| Complete source keys | 0 | 0 |
| Indexed with live attributes | 3,677 | 3,554 |
| Verified direct skips / stored indirect skips | 0 / 0 | 0 / 0 |

The diagnostic drive recovered archive space and recorded 1,043 new targeted CPU views with zero targeted capacity failures. The indirect log filled all 32,768 slots, so the input history report declined to update. The source report listed 76 distinct first-failure signatures, including 56 inline buffer views, 12 table moves, five device-only views and three external shifts. These counts describe distinct signatures. They cannot show the share of attempts that each condition blocked.

Among 8,470 validated single-group samples, 61 matched complete geometry after expansion. Three program pairs accounted for 54 of those matches. They lacked verified input keys before expansion. On the direct path, 420 repeat comparisons across 22,917 vertices retained the same attributes while positions changed. No complete position match occurred. No result identifies a road or proves a frame time saving.

Main GPU timing averaged 91.61 ms over 1,885 sampled frames with 96.17% coverage. General compute averaged 40.78 ms. The 28.46 ms mesh interval includes 8.15 ms of expansion compute, 15.28 ms of raster work, 3.46 ms of compaction and 1.57 ms of preparation. Avoid double counting these subintervals. Programs `39f0e9aeb156a61c` and `8bbc` (prefix) averaged 6.96 and 3.10 ms respectively, with 488 unresolved image observations at 14 sites.

## Test 45 implementation

[Two-drive guide](../dev/test45/README.md) · [Native changes](../dev/test45/runtime.patch) · [Manifest](../dev/test45/build.json)

- Check inline heap views against the bound descriptor. Only use the declared length when the shader uses a bounded slot. Otherwise require the complete reachable range. Preserve external shifts through the live host metadata buffer. Retain the original path for unbounded, mutable, stale or unowned data.
- Make the four newest mesh families eligible for exact cached-page lookup, including descriptor index 4. Prioritize the three most frequent post-expansion matches and broaden the search for repeated inputs. An index-page hit still uses live vertex work.
- Limit out-of-window samples to 4,096 so the route can use the remaining capacity. Preserve the real 32,768 saturation check. The asynchronous attempt log is separately capped at 131,072 rows. Compare it to the independent counters before interpreting percentages.
- Sample fully held device views on the graphics queue only during Diagnostic. The readback limit is 64 KiB per view, 4,096 copies and 32 MiB total per session. Compare complete contents after retirement and export only session-local classes. Keep this evidence outside the rendering decision.
- Test three- and four-point predictions on unseen vertices of each repeat draw. Preserve live rendering while measuring error. Trace changes in image dimensions, host backing and binding events for the two expensive compute programs. Keep both dispatches live until their inputs and consumers are understood.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52482078474) at `a650c187e170` recorded 3,737 passes, 0 failures and 79 ignored across the native test summaries. The launcher checks the package, executable and AMD helper against the manifest. The Windows checks use fixtures. Results on the RX 5500 XT and the number of in-game skips are still unknown.

## Test 45 driving results

Both December 29 drives completed their three-minute manual segments at native 1920 × 1080. Both used candidate `a650c187e170`.

| Drive | Frames | Mean FPS | Mean ms | P99 ms | Peak ms | 1% low FPS | Minimum VRAM headroom |
|---|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 2,023 | 11.24 | 88.94 | 110.55 | 149.69 | 8.70 | 591 MiB |
| Clean | 2,016 | 11.20 | 89.25 | 113.70 | 128.01 | 8.57 | 643 MiB |

The Clean mean was 1.76 ms slower than Test 44 and minimum VRAM headroom rose by 163 MiB. The Clean GPU busy metric was 99.17%. One drive cannot establish a reliable performance change.

| Verification | Diagnostic | Clean |
|---|---:|---:|
| Input checks | 55,080 | 54,415 |
| Descriptor table blocks | 7,629 | 7,560 |
| Ownership or protection blocks | 13,787 | 12,861 |
| Range or other limits | 33,664 | 33,994 |
| Verified keys | 0 | 0 |
| Local indices with live vertices | 2,615 | 4,202 |
| Verified direct skips / indirect stored skips | 0 / 0 | 0 / 0 |

The Diagnostic coverage log ended with a 14-byte fragment. The old report rejected the file. All 55,131 complete rows matched the Test 46 coverage format. Of those, 55,087 fell in the manual window. This is seven more than the native aggregate, so the raw and native totals are reported separately. Among those rows, 33,671 failed because the full readable range of an inline heap view was unknown, 13,787 required device-only data, 7,616 failed a buffer shift check and 13 reported a moved table. The 64 KiB view on `45f0` repeated across all 477 observations. The 2 KiB view on `674b` had 739 different contents in 1,120 observations and no repeats across positive epochs. One stable view cannot establish a complete shader input set.

The indirect session log contained 20,930 commands, below the 32,768 cap. The previous input history was still unavailable under the new build or bank. Of 5,617 validated single-group samples, 48 matched completed geometry after expansion. All lacked input keys.

### What to compare on the next drive

Use the first failed check per command in the Diagnostic manual segment. Compare the share of checks that get past each obstacle within the same shader family. A new rejection reason means the renderer reached another check. Count a full skip only with separate completion evidence.

| Mesh prefix | Test 45 first obstacle | Observations | Test 46 question |
|---|---|---:|---|
| `4438` | Unknown readable extent at dword 8 | 7,608 | Can a fixed shader access prove the extent for this strong prediction candidate? |
| `f526` | Unknown readable extent at dword 8 | 7,052 | Does the same check help when vertex attributes vary? |
| `ff2a` | Unknown readable extent at dword 16 | 8,081 | Does the program actually read a bounded part of this large view? |
| `7eef` | Shift before the declared view | 7,616 | Does the same allocation cover the entire aligned range? |
| `45f0` | Device-only data at dword 0 | 8,084 | Which checks remain after the first device-only view? |
| `674b` | Device-only data at dword 424 | 5,703 | Can the template predict later poses even when a pre-draw input changes? |

### Geometry prediction

| Mesh prefix | Same-attribute comparisons | Within position and quarter-pixel checks | Exact |
|---|---:|---:|---:|
| `4438` | 228 | 225 | 0 |
| `674b` | 57 | 57 | 0 |
| `7eef` | 160 | 3 | 0 |
| Total | 445 | 285 | 0 |

The two strongest families passed 282 of 285 comparisons. Across all three families the passing draws accounted for 11,857 of 22,890 held-out vertices. Those predictions used live anchors and retrospective knowledge of the attributes. They cannot establish world coverage or recovered frame time.

Main GPU timing averaged 88.84 ms over 1,993 timed frames with 98.52% coverage. General compute averaged 40.14 ms. Mesh work averaged 26.48 ms including 7.68 ms expansion compute, 14.17 ms raster, 3.18 ms compaction and 1.45 ms preparation. The two highest-cost compute programs averaged 6.83 and 3.19 ms. Each submitted 2,024 times across 2,024 epochs. The host image dimensions and records agreed for 492 previously unresolved observations, but changing slots prevented reliable identity tracking.

## Test 46 implementation

[Two-drive guide](../dev/test46/README.md) · [Native changes](../dev/test46/runtime.patch) · [Manifest](../dev/test46/build.json)

- Patrick Assets now learns compact local triangle indices, attributes and anchor coefficients from observed geometry. Saving requires an initial observation and two independent later poses with matching attributes, clipping, position and projected depth. Clean checks a bounded sample against prior templates. The pass salt stays launch-local.
- Patrick Render uses the translator’s constant-offset read analysis to establish a bounded readable span for eligible inline descriptors. A shifted view can qualify only when the entire aligned span has matching backing and offsets. Unknown accesses keep live rendering.
- GPU-only inputs still veto publication. A read-only inspection identifies the next blocking view without granting a replay key. The source report retains complete rows before a truncated final fragment and continues rejecting malformed interior data.
- Patrick Compute follows anonymous image identities across rotating descriptor slots and measures calls and submissions per epoch. Both expensive programs remain active. A resource identity cannot prove unchanged contents.
- Both profiles retain native 1080p, full effects and SharedCache. Diagnostic trains. Clean reloads and can perform up to 128 sparse post-expansion checks. No stored template prediction is used as a draw authorization.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52492204465) at `63251c91a2e9` recorded 3,746 passes, 0 failures and 79 ignored across the native test summaries. The launcher checks the package, executable and AMD helper against the manifest. The Windows checks use fixtures. Results on the RX 5500 XT and the number of in-game skips are still unknown.

## Test 46 driving results

Both December 29 manual recordings completed at native 1920 × 1080 on candidate `63251c91a2e9`. The first drive trained the template cache. The second drive used the same rendering settings and a read-only template inventory.

| Drive | Mean FPS | Mean ms | P99 ms | Peak ms | 1% low FPS | Minimum VRAM headroom | GPU busy |
|---|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 11.20 | 89.28 | 111.43 | 671.62 | 6.99 | 514 MiB | 98.84% |
| Clean | 11.33 | 88.27 | 112.48 | 119.59 | 8.73 | 618 MiB | 99.14% |

The Clean average was 0.98 ms lower than Test 45 and minimum VRAM headroom fell by 25 MiB. A single pair of runs cannot establish a speedup. The 671.62 ms Diagnostic outlier is included. A recheck of the session logs found seven startup shader misses in Diagnostic and zero in Clean. Neither drive added shader misses after startup.

| Verification | Diagnostic | Clean |
|---|---:|---:|
| Native source checks | 55,314 | 55,415 |
| Verified source keys | 0 | 0 |
| Verified direct skips | 0 | 0 |
| Verified indirect stored skips | 0 | 0 |
| Local indices with live attributes | 3,657 | 4,139 |

The raw coverage window contained 55,340 observations, 26 more than the native counter. Of those observations 41,214 stopped on GPU-only inputs, 14,111 on unknown readable extents and 15 on moved tables. The shifted view in `7eef` and the inline view in `4438` advanced to later checks. All 7,283 follow-up observations for `4438` reached a view type issue at slot 1, dword 24. In `674b` another device-only view at slot 1, dword 32 blocked all 6,593 follow-ups.

### Stored geometry across launches

| Shader family | Diagnostic samples | Saved | Revoked during training | Same-session validations | Clean samples | Prior validations |
|---|---:|---:|---:|---:|---:|---:|
| `4438` | 307 | 44 | 5 | 77 | 2 | 1 |
| `674b` | 98 | 5 | 0 | 47 | 9 | 3 |
| `7eef` | 205 | 1 | 0 | 0 | 55 | 0 |
| `f526` | 241 | 0 | 0 | 0 | 16 | 0 |
| Total | 851 | 50 | 5 | 124 | 82 | 4 |

All 45 active templates loaded on the next launch. Four observations passed the position, projection and clip checks across 147 held-out vertices using 16 live anchors. None was bit-exact. One mismatch disabled a template in memory. Four later observations encountered a revoked entry and 73 missed. Clean left the disk inventory unchanged.

The 405 examples from `4438` and `674b` all had an immutable source record. For `4438` each root buffer contained 128 bytes plus 20 bytes per used vertex. The same length rule held for `f526`, where 21 distinct root records yielded 241 first observations and no saved templates. This counterexample rules out accepting the size or the root alone as proof of geometry.

Joining those 405 Diagnostic observations to their root inputs gave 89 distinct record IDs for `4438` and 12 for `674b`. Of the 101 IDs, 49 were associated with a save and five later had an invalidation. Of the remaining 44, 32 also had a subsequent successful validation during that drive. These are within-drive associations. Test 47 checks whether the same source bytes can select those meshes on another launch. The 44 IDs do not establish a count of unique world objects.

### Compute observations

Across 1,994 GPU-timed frames with 98.91% coverage, main GPU time averaged 89.28 ms. General compute averaged 40.06 ms and mesh work 27.26 ms, including 7.76 ms expansion, 14.72 ms raster, 3.30 ms compaction and 1.48 ms preparation.

Programs `39f0` and `8bbc` averaged 6.81 and 3.22 ms. Each recorded 2,016 submissions in 2,015 epochs. Of 14 sampled image bindings, 11 kept one identified object, two switched between objects and one remained unidentified. A stable image can change contents. Both passes remain enabled.

## Test 47 implementation

[Two-drive instructions](../dev/test47/README.md) · [Native changes](../dev/test47/runtime.patch) · [Build manifest](../dev/test47/build.json)

- Patrick Assets links immutable input data to qualified templates for `4438` and `674b`. On restart it assembles 16-bit triangle indices and interleaves local basis coordinates with vertex attributes. Ambiguous mappings and invalid records cannot become verified draws.
- Patrick Render records candidate selection before expansion and scores the selected mesh against the completed original. The independent renderer still requires complete input evidence to skip a dispatch. The new lookup cannot enable a skip by itself.
- The diagnostic source study tries fixed layouts of floating-point and signed 16-bit coordinates. It reports unique and ambiguous fits separately. The device-input study correlates up to six views from one command with the completed draw. No GPU pointers or source bytes go into the report.
- The Clean sampler uses active templates to weight families, then relaxes the selection rule over successive presents. The 128-sample limit stays in place. The new sample distribution makes raw hit rates unsuitable for estimating coverage or savings.
- Patrick Compute classifies accesses in the shader and records the first observed later overlap on the same sampled list. The evidence distinguishes a possible overwrite from a later read or atomic operation.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52501259801) at `138c3cdd4c44` recorded 3,760 passes, 0 failures and 79 ignored across the native test summaries. The launcher verifies the package, executable and AMD helper against the manifest. The automated tests use fixtures. Actual selection accuracy and GPU work saved on the RX 5500 XT require gameplay measurements.

## Test 47 driving results

Both three-minute manual captures completed on December 29 at native 1920 × 1080, build `138c3cdd4c44`, on the RX 5500 XT 8 GB. Both enabled the local geometry path.

| Drive | Frames | Mean FPS | Mean ms | P99 ms | Peak ms | 1% low FPS | Minimum VRAM headroom | GPU busy |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 1,999 | 11.11 | 90.01 | 114.33 | 122.20 | 8.55 | 488 MiB | 99.03% |
| Clean | 2,014 | 11.19 | 89.35 | 113.72 | 124.99 | 8.57 | 624 MiB | 99.08% |

Clean took 1.08 ms longer per frame than Test 46. The single repeat provides no evidence of a speedup. The two drives use different instrumentation and cannot measure the cost of turning the feature on or off.

### Can the cache select the right mesh before expansion?

Diagnostic loaded 45 active templates, saved 41 and invalidated nine, leaving 77. It established 81 new input links. Clean loaded all 77 templates and assembled 72 indexed PC mesh candidates. The template and link inventories count different things.

| Clean sample | Reviewed | Selected early | Confirmed | Triangles in confirmed draws | Vertices in confirmed draws |
|---|---:|---:|---:|---:|---:|
| `4438` | 69 | 50 | 50 | 1,953 | 2,628 |
| `674b` | 16 | 1 | 1 | 6 | 8 |
| Both families | 85 | 51 | 51 | 1,959 | 2,636 |

Of these 85 observations, 30 lacked a matching index entry and four had no input locator. The 51 early selections all passed after the original draw. They used 195 live anchor vertices to check the other 2,441. The wider template check recorded 54 prior matches among 117 samples, including these 51. No prior match was bit-exact. The sampler favors trained inputs and can check the same mesh many times. These counts do not measure coverage of the world or identify roads.

Diagnostic recorded 2,802 indexed operations with live attributes and Clean recorded 3,449. Both recorded zero verified direct skips, zero fully stored indirect expansions and zero verified roads. No GPU savings can be attributed to stored geometry yet.

### What still changes?

The Diagnostic survey joined 134 sets of device inputs for `4438` and 21 for `674b`. All 155 sets were distinct. Each stopped at a constant-buffer view within a larger heap. For `4438`, all 8,044 raw follow-ups located a declared 480-byte region at slot 1, dword 24 after the 64-byte object input at dword 8. This region is a candidate source of camera information. Its purpose remains unconfirmed.

The GPU timing sample covered 1,923 frames (96.2%). General compute averaged 40.33 ms. Mesh work averaged 27.02 ms, including 7.83 ms expansion, 14.45 ms raster, 3.26 ms compaction and 1.49 ms preparation. Replacing expansion still leaves material shading, rasterization and other passes. Any associated compute savings need separate evidence.

Across 63 observations of each output, four of five `39f0` buffers had evidence of later reads or atomic access. A 2,088,960-byte buffer overlapped a store from `f22a`. Ten `8bbc` image outputs overlapped `bc6c` bindings, including eight with only store instructions identified on the later binding. Unknown views and special accesses remain. Neither program is safe to remove on this evidence.

### Cache and errors

Tests 46 and 47 had the same seven Diagnostic startup shader misses and none on Clean. Neither Test 47 session added misses after startup. The session shader error counters were 630 and 631 respectively, identical to Test 46. Both tests logged zero shader store errors and zero audit errors. No panic or device loss was recorded in either Test 47 manual window. The shader error counters remain unresolved and are separate from cache misses.

## Test 48 implementation

[Two-drive guide](../dev/test48/README.md) · [Native changes](../dev/test48/runtime.patch) · [Verified build](../dev/test48/build.json)

- Retain Test 47 input links and templates. Sample the bounded 480-byte region where its descriptor, declared length and backing allocation agree. Join snapshots to completed samples by command, shader pair and epoch. Never infer that a shader reads only the declared prefix.
- Learn a local calibration from a confirmed original draw. On later draws, test camera and object matrix conventions, translations and combined transforms. Prediction uses a frozen model, prior calibration and new inputs. Validation compares every vertex, including the former anchors, with the original GPU result. The GPU still performs expansion. The comparison runs after retirement.
- Count motion, ambiguous formulas and earlier-launch matches separately. Track which formulas survive successive moving observations of a model. Screen-space bounds describe the projected vertices before visibility testing. They cannot identify roads or establish how many pixels reached the screen.
- Follow two later contacts with sampled compute outputs on the same command list. Compare byte ranges, image mip levels, slices, indirect arguments and root constants. These observations cannot establish that an entire resource was overwritten. Keep both compute programs enabled.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52510843676) at `e92f0dd25bc5` recorded 3,770 passes, 0 failures and 79 ignored across the native test summaries. Patrick verifies the package, runtime and AMD helper against the manifest. These checks use synthetic inputs. Gameplay results on the RX 5500 XT are pending.

## Test 48 driving results

On December 29, 2026, both three-minute manual drives completed at native 1920 × 1080 on the RX 5500 XT 8 GB. The runtime was `e92f0dd25bc5`. The table uses the manual frame and benchmark summaries. Headroom is the smallest sampled local memory budget minus usage during the benchmark.

| Drive | Frames | Mean FPS | Mean ms | P99 ms | Peak ms | 1% low FPS | Minimum VRAM headroom | GPU busy |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Diagnostic | 2,008 | 11.16 | 89.60 | 111.16 | 120.74 | 8.77 | 550 MiB | 99.14% |
| Clean | 2,013 | 11.19 | 89.35 | 115.59 | 169.89 | 8.01 | 506 MiB | 98.83% |

Test 47 and Test 48 both averaged 89.35 ms on Clean when rounded to two decimals. The slowest Test 48 Clean frame took 169.89 ms and 337 frames took at least 100 ms. This pair of drives offers no evidence of a performance gain. Both runs queued 83,680 pipeline history entries and reported zero startup and session shader cache misses in the shader summary. The separate session shader error counts were 631 Diagnostic and 629 Clean, with zero shader store or audit errors. A warm cache does not establish complete shader support.

### What did the camera prediction achieve?

The Diagnostic session started with 77 active templates, saved 14 and invalidated six. Clean opened with 85 and assembled 81 indexed models from prior input links. The table covers the two shader pairs under study during the manual windows. A confirmed selection still needs live anchor positions for its initial check. The subsequent prediction must construct every position, including those anchors, from earlier calibration and new inputs.

| Stage | Diagnostic | Clean |
|---|---:|---:|
| Sampled draws in the two families | 720 | 79 |
| Selected before expansion | 343 | 50 |
| Confirmed with the live anchor check | 337 | 47 |
| Confirmed with input sources available | 79 | 19 |
| Draws with a prediction to score | 37 | 14 |
| Individual formulas scored | 1,914 | 700 |
| Draws passing at least one independent projection | 2 | 0 |
| Indexed commands that still required live attributes | 2,940 | 4,044 |
| Verified complete mesh skips | 0 | 0 |

The `674b` draw passed one formula for all 20 vertices and covered a projected bounding box of only 3 × 4 pixels. The `4438` draw passed two formulas for 120 vertices. Its 59 × 7 pixel bounds lay in the top half of the screen. Both recorded site 322, method 1 as their best match, and both relied on calibration from the same launch. Neither established repeated success on a moving model. Clean tested only two distinct models across its 14 draws. Three early selections failed their pose check. The 47 confirmations spanned 1,444 triangles and 1,961 vertices, all outside the lower half of the view.

### Where should we look for road geometry?

The separate `f526` and `61d4` shader pair produced 83 broad projected candidates near the lower center before occlusion. Its largest candidate covered about 315,187 projected pixels. The surface analysis found repeated shapes but no exact repeated attribute set. These candidates may include other objects. The whole pair accounted for 0.00424 ms of mesh compute and 0.03808 ms of raster time per measured frame. These numbers cover the pair's draws across the route. They do not measure the expense of all roads or the savings from a replacement.

### Compute and raster timing

The Diagnostic GPU timing covered 1,930 frames (96.12%). General compute averaged 40.12 ms. The 27.02 ms mesh category included 7.74 ms expansion, 14.64 ms raster, 3.20 ms compaction and 1.43 ms preparation. These are parts of the measured frame. Eliminating expansion would leave shading, visibility, rasterization and other live work.

Two important programs were `39f0` (6.78 ms) and `8bbc` (3.28 ms). A 2,088,960-byte output from `39f0` overlapped a later `f22a` binding. The ten image outputs tracked from `8bbc` overlapped `bc6c` bindings and eight also had a later `c7fe` contact. Programs can cover different regions of the same resource. Those observations alone provide no basis for dropping a pass.

## Test 49 implementation

[Two-drive guide](../dev/test49/README.md) · [Runtime patch](../dev/test49/runtime.patch) · [Build manifest](../dev/test49/build.json)

- Preselect the Test 48 camera calculation at byte offset 352 in the declared 480-byte window, combined with the object origin. Test eight alternatives, including higher-precision and camera-relative calculations. Keep a per-model record of contradictory results, prior launches and repeat epochs. Only scoring sees the held-out reference positions.
- Study `f526` geometry independently of its changing attributes. Require matching ordered indices and track which attribute words changed. Test whether a projected triangle contains pixel (960, 821). Occlusion, material identity and road classification remain open.
- Keep existing geometry data. Import compatible object and camera calibrations in memory only when the stored model and anchors agree. Diagnostic can append checksummed records to a separate bounded file. Clean reads them without training.
- Capture up to four disjoint input sets on one graphics list within the existing 64 KiB allocation. Return the allocation quota when a list is dropped. Give Clean rotating opportunities to inspect all three families and prioritize paired inputs. Keep one output sample per 16 presents at most and 128 per run.
- Rotate existing compute probes to compare indirect workgroup counts, input ranges, output overlap and earlier argument bindings. Flag unknown or incomplete samples. Continue running the original compute passes and mesh expansion for reference.

The next decision depends on repeatable projections on previously stored geometry. An actual replacement also requires verified attributes, inputs available before dispatch, original visibility and material behavior, and evidence of the skipped dispatch. Timing the benefit will require matched runs with and without that replacement.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52519579792) at `968fb57dcd66` recorded 3,782 passes, 0 failures and 79 ignored tests across the native summaries. The manifest pins the archive, renderer and AMD helper by SHA-256. Hardware results require both drives.

## Test 49 driving results

Both three-minute manual runs completed on the RX 5500 XT 8 GB at native 1920 × 1080 using `968fb57dcd66`. Both enabled local geometry. Clean measures driving performance. Diagnostic supplies the GPU timings. This comparison cannot isolate the effect of the cache.

| Metric | Diagnostic | Clean |
|---|---:|---:|
| Frames | 2,014 | 2,039 |
| Average FPS | 11.19 | 11.33 |
| Mean frame time | 89.34 ms | 88.25 ms |
| P99 frame time | 110.68 ms | 113.66 ms |
| 1% low FPS | 8.75 | 8.41 |
| GPU busy | 99.04% | 99.07% |
| Longest frame | 126.52 ms | 155.43 ms |
| Frames of at least 100 ms | 306 | 268 |
| Minimum VRAM budget margin | 531 MiB | 608 MiB |
| Indexed commands requiring live attributes | 3,553 | 3,987 |
| Verified direct or stored full mesh skips | 0 | 0 |

Clean averaged 1.10 ms less than Test 48 Clean and recorded 69 fewer frames at or above 100 ms. A single drive with changing traffic cannot establish a speedup. Both launches queued 83,681 pipeline replays with no reported shader misses. The runtime also reported 631 Diagnostic and 629 Clean shader errors, unchanged from Test 48. Both reported zero shader store or audit errors.

### What repeated on a later launch?

The preselected Test 49 formula ran on only five scored Clean draws. All five passed. One `674b` model passed across three epochs with no observed contradiction. None of the consistent models covered the road probe. A second calculation, method 256, combined the old inverse camera, object motion and new camera at higher precision. Its results below are exploratory. A pass requires matching every vertex on the draw.

| Mesh and pixel pair | Diagnostic passes / attempts | Clean passes / attempts | All scored Clean draws |
|---|---:|---:|---:|
| `4438 / af0c` | 48 / 48 | 8 / 9 | 9 |
| `674b / 8607` | 1 / 1 | 4 / 4 | 4 |
| `f526 / 61d4` | 32 / 46 | 32 / 37 | 59 |
| Total | 81 / 95 | 44 / 50 | 72 |

All 44 Clean passes used data from earlier launches, with 33 from the current store and 11 from compatible older calibrations. The 32 Diagnostic surface passes used data learned during that drive. The 32 Clean surface passes used saved records. The 22 Clean observations where method 256 could not run were all in the surface family. Across 338 comparable surface observations in both drives, the same three four-byte fields at vertex offsets 44, 48 and 52 changed. The ordered index lists matched and the other nine attribute fields stayed fixed in those comparisons. This gives us a specific reconstruction problem to test.

The wider Diagnostic surface search found 117 broad lower-center candidates for `f526`. The independent prediction samples tell a more limited story. None of the 64 surface passes in the table had an on-screen vertex in the lower half of the view. Of seven observations covering the lower-center point, five lacked paired inputs, one was invalid and one failed prediction. No pass identifies a visible road.

### GPU costs

The main queue averaged 89.29 ms across 1,998 timed frames (99.21% coverage). General compute used 40.13 ms. Mesh work used 26.73 ms, including 7.66 ms expansion, 14.47 ms raster, 3.18 ms compaction and 1.43 ms preparation. The three entire pairs above accounted for just 0.124 ms of expansion and 0.179 ms of raster. The most expensive measured pair, `45f0 / 59b1`, used 0.459 ms of expansion and 1.865 ms of raster. Moving geometry to the cache would still leave raster work.

The two leading general compute programs were `39f0` at 6.83 ms and `8bbc` at 3.15 ms. All 32 complete adjacent samples of `8bbc`, `bc6c` and `c7fe` contained nonzero work in all three programs. Their combined counts ranged from 2,191 to 2,293 groups even as individual counts shifted. Shared inputs and output contacts may reflect work split across regions. We need to establish what produces the different argument ranges before combining or removing any work.

## Test 50 implementation

[Two-drive guide](../dev/test50/README.md) · [Runtime patch](../dev/test50/runtime.patch) · [Build manifest](../dev/test50/build.json)

- Build a typed 16-bit index buffer and an interleaved vertex buffer in memory when opening earlier SharedCache models. Store float32 positions relative to a high-precision origin and reject a mesh that fails a projection back to its training view. Project forward with the new camera so the new view needs no inverse.
- When the sampled input data becomes available, build the candidate before opening the live reference output. Test object-origin motion on the three changing fields. Report up to eleven other explanations independently. A search over alternate camera locations can explain a failed prediction without changing its score.
- Check the ordered triangles, clipping, position and all other vertex bytes. Compare triangle coverage, winding and depth at up to 577 screen points. Report how many points the mesh covers and whether the lower-center point matched. Track repeated matches and contradictions across epochs and distinguish tolerant positions from an exact stream.
- Trace sampled buffer ranges for five general compute programs, including the 12-byte indirect dispatch arguments. Keep partial ranges, ambiguous overlaps and command-list boundaries distinct. Reuse the existing samples without additional GPU readback.
- Preserve both drives, full effects and the existing shader and geometry cache format. The new CPU reconstruction runs after GPU work and carries no authority to skip a draw. A future live path still needs the right inputs at dispatch, verified visibility and material behavior, and receipts for omitted expansion. Any time saving needs a matched comparison with the path disabled.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52526933915) at `068934db6e8a` recorded 3,791 passes, 0 failures and 79 ignored tests across the native summaries. The manifest pins the archive, renderer and AMD helper by SHA-256. Hardware results require both drives.

## Test 50 driving results

Both three-minute manual drives completed at native 1920 × 1080 on the RX 5500 XT 8 GB. Both used the candidate with SharedCache enabled. The Clean drive provides our performance reference.

| Measurement | Diagnostic | Clean |
|---|---:|---:|
| Frames | 2,001 | 2,021 |
| Average FPS | 11.13 | 11.23 |
| Mean frame time | 89.88 ms | 89.04 ms |
| P99 frame time | 110.10 ms | 108.99 ms |
| 1% low FPS | 8.95 | 8.76 |
| GPU busy | 98.99% | 99.14% |
| Longest frame | 116.24 ms | 177.84 ms |
| Frames of at least 100 ms | 350 | 246 |
| Minimum VRAM budget margin | 593 MiB | 619 MiB |
| Indexed commands requiring live attributes | 3,817 | 4,160 |
| Verified direct or stored full mesh skips | 0 | 0 |

Compared with Test 49 Clean, average frame time rose by 0.78 ms and P99 fell by 4.67 ms. Traffic and route differences can affect both. We have no measured gain from bypassing expansion. Diagnostic queued 83,681 pipeline replays and Clean queued 83,680. Each reported zero shader misses, zero store or audit errors and 631 shader errors in a separate counter.

### Reconstructing a mesh from SharedCache

For each scored draw Patrick reconstructed a stored model using the current view and object motion on the CPU. A complete match required the same ordered indices, positions within tolerance, exact remaining vertex bytes and agreement at sampled screen points. This comparison took place after the original GPU work.

| Mesh / pixel | Diagnostic complete / scored | Clean complete / scored | Complete draws covering a sample, Diagnostic / Clean |
|---|---:|---:|---:|
| `4438 / af0c` | 68 / 68 | 10 / 11 | 8 / 3 |
| `674b / 8607` | 2 / 2 | 2 / 2 | 0 / 0 |
| `f526 / 61d4` | 0 / 72 | 0 / 59 | 0 / 0 |

The first two families reconstructed 2,127 triangles in Diagnostic and 366 in Clean across complete draws. None had bit-identical positions throughout. No complete draw covered the lower-center point. These counts describe repeated draws and cannot tell us how many distinct world objects appeared on screen.

The large-surface family `f526` had 95 captured input packets for 410 Diagnostic observations and 59 for 76 Clean observations. Of the draws we could score, 54 and 37 respectively passed the position test. The three changing fields at byte offsets 44, 48 and 52 prevented full matches. None of the twelve tested formulas reproduced all three fields across a whole draw, even within tolerance.

Eight sampled Diagnostic surfaces covered pixel (960, 821) before occlusion. Seven lacked paired inputs. On the eighth, 12 of 15 vertices projected within 0.047 pixels. Three vertices were behind the camera. Requiring every vertex to project was the sole position failure on 30 of 40 failed surface comparisons across both drives. We need to compare the portions left after clipping and still verify the material fields. Coverage by itself cannot identify a visible road.

### Where the GPU spent time

The main queue averaged 89.79 ms over 1,982 timed frames. General compute used 40.39 ms. Mesh work used 26.93 ms, including 7.77 ms of expansion, 14.48 ms of raster, 3.22 ms of compaction and 1.46 ms of preparation. The three entire shader pairs above used only 0.127 ms of expansion and 0.187 ms of raster. Even a successful replacement on these pairs would need wider coverage to affect frame time significantly.

Two general compute programs, `39f0` and `8bbc`, accounted for 6.89 and 3.23 ms. In 61 sampled chains, `8bbc`, `bc6c` and `c7fe` shared a 293,760-byte payload and used distinct 12-byte argument records at offsets 64, 32 and 0. In 31 adjacent samples the 97,920-byte output range of `39f0` reappeared as an input to that program. Range overlap cannot prove a dependency or justify skipping work.

## Test 51 implementation

[Two-drive guide](../dev/test51/README.md) · [Runtime patch](../dev/test51/runtime.patch) · [Build manifest](../dev/test51/build.json)

- Run a D3D12 compute shader before the original expansion on selected single-group draws. Rebuild vertices and ordered 16-bit indices in private GPU buffers from stored geometry and that draw's object and camera inputs. Verify the returned draw ID, model, counts and output against the original after the GPU finishes.
- Spread input captures across four slots, retry eligible captures and sample large surfaces more often. Report missing models, missing inputs, unavailable device results and mismatches separately.
- Keep the strict position result. For partly projected draws, clip triangles to the view on the CPU and independently compare the CPU and GPU predictions with the original. Check geometry, winding, depth and up to 577 coverage points before occlusion. Track repeated models and lower-center matches separately.
- Evaluate up to 32 alternatives for the changing fields. Distinguish relationships observed in live output from values Patrick can predict before that output exists.
- Follow seven compute programs and identify the dispatch behind sampled buffer contacts. Separate possible reads, writes and atomic operations. No work is removed on the strength of a range overlap.
- Preserve the shared cache format, save, full effects and two profiles. The new path compares output while the original draw renders. A visible replacement still needs repeatable in-game matches, an actual omitted dispatch and a timing comparison against a control.

The Windows WARP software renderer ran the production reconstruction shader twice with different synthetic model offsets. Both dispatches shared one scratch buffer. The test checked the transformed positions, copied field, packed indices and identifiers for both 128-vertex records, plus the three generated fields on the surface record. Separate tests exercised near-plane crossings, rejected depth errors and checked stale receipts. Actual game inputs, RX 5500 XT precision and road visibility still need testing.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52536714395) at `8bb098479506` recorded 3,801 passes, 0 failures and 79 ignored tests across the native summaries. The manifest pins the archive, renderer and AMD helper by SHA-256. Hardware results require both drives.

## Test 51 driving results

The RX 5500 XT 8 GB completed one manual Diagnostic drive from the usual save. We are using one Diagnostic drive per test while developing static geometry. Clean remains available for performance checks. We will need matched runs with replacement enabled and disabled to measure savings once Patrick Render can present a replacement.

| Manual Diagnostic measurement | Result |
|---|---:|
| PresentMon frames | 1,986 |
| Recorded span | 179.82 s |
| Average FPS | 11.04 |
| 1% low FPS | 8.28 |
| Mean frame time | 90.58 ms |
| P99 frame time | 117.34 ms |
| Longest frame | 127.55 ms |
| Frames of at least 100 ms | 407 |
| GPU busy | 98.89% |
| Minimum VRAM budget margin, scene samples | 511 MiB |
| Indexed commands requiring live attributes | 3,819 |
| Verified direct or full stored expansion skips | 0 |

The first internal size, observed internal size and output were 1920 × 1080. A stale Test 47 label in the runtime failed the Test 51 sizing check. The harness withheld the automatic performance comparison. The manual capture completed with AMD coverage. Opening capture gaps are excluded from these figures. All 83,681 listed pipelines were queued. The session reported zero shader misses, zero store or audit errors and 629 separate shader errors.

### GPU reconstruction from earlier launches

The independent compute shader ran before the original expansion. Every scored device result had the expected draw and model identifiers and ordered indices. Position checks used a quarter-pixel limit and a depth tolerance of 0.00001. Strict complete matches required a moving view, all vertices projecting successfully, matching attributes byte for byte and no disagreement on the sampled grid.

| Mesh / pixel pair | Scored GPU draws | Strict positions | Additional clipped geometry matches | Strict complete | Complete with sampled coverage |
|---|---:|---:|---:|---:|---:|
| `4438 / af0c` | 169 | 167 | 0 | 167 | 10 |
| `674b / 8607` | 8 | 8 | 0 | 8 | 0 |
| `f526 / 61d4` | 476 | 361 | 49 | 0 | 0 |

The first two pairs reconstructed 175 complete draws containing 5,882 triangles. They included 45 models with consistent results in multiple epochs. None covered the lower-center probe. These are observations of draws. They do not count distinct objects or identify a road.

For the large-surface pair `f526`, 410 of 476 draws matched geometry when including nondegenerate clipped triangles. Of those, 228 covered at least one sample and 31 covered the lower-center point, including 28 matches found through clipping. Separately, the old all-forward reference probe identified 15 lower-center draws. Seven of those lacked input packets despite both input sites being present. The other eight had five strict position failures and three attribute failures. The clipped and all-forward probe populations overlap.

### What prevented a complete large-surface match?

All 476 scored surfaces had changing values at offsets 44, 48 and 52. The strongest CPU method added the change in clip X, Y and W to the three prior field values. It met the per-field tolerance on 424 draws and was bit-exact on zero. Fifty of the 52 misses also failed the strict CPU position check. Joining the two paths by draw ID yielded 396 GPU geometry matches with a close CPU prediction, including 215 with grid coverage and 27 at the probe. Each of the five models observed at the probe also had at least one failure. This requires an independent GPU experiment before any replacement decision.

### GPU costs

The main queue averaged 90.38 ms across 1,907 frames in 33 windows, with 96.02% timing coverage. General compute used 40.26 ms. Mesh work used 27.78 ms, including 8.24 ms of expansion, 14.64 ms of raster, 3.39 ms of compaction and 1.51 ms of preparation. The three entire shader pairs together accounted for 0.201 ms of expansion and 0.250 ms of raster. Successful replacements on these pairs alone would have a small direct impact. Broader eligibility and independent timing controls remain necessary.

## Test 52 implementation

[Diagnostic guide](../dev/test52/README.md) · [Runtime patch](../dev/test52/runtime.patch) · [Build manifest](../dev/test52/build.json)

- At load time, encode the earlier field minus the earlier projected coordinate for each of the three changing values on every surface vertex. Add these differences to the new GPU projection before the original expansion runs. The SharedCache format and files stay compatible.
- Require exact opaque bytes and keep tolerant fields separate from exact matches. Report whole-mesh precision, constant offsets, possible view jitter and eight alternative formulas. Results derived from the original output remain explanatory only.
- Use a bounded background worker with its own D3D12 queue to rasterize selected retired generated and original positions with the same verified 16-bit index sequence. Compare primitive masks and maximum depth at every pixel of a reduced overview and a native-density crop. No material, color or scene occlusion result is inferred. Missing or empty views earn no coverage match.
- Reuse private capture buffers after command-list reset. Retain at most 24 idle pairs and reserve eight of the 192 allocations for known large surfaces under pressure. Track individual reasons for rejected requests and join them to the manual recording.
- Correct the first-query sizing message and check for obsolete labels and mixed render sizes. Preserve the optional Clean menu entry and make Diagnostic the only requested run. There is no green highlight while the visible renderer still executes the original expansion.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52543804093) at `9520333d9f58` recorded 3,806 passes, 0 failures and 79 ignored tests across the native summaries. The Windows software rasterizer exercised identical, displaced and depth-altered indexed triangles. This validates the private draw comparison on synthetic geometry. The RX 5500 XT drive will determine coverage on actual models. The launcher checks SHA-256 for the archive, renderer and AMD helper.

## Test 52 driving results

One complete three-minute Diagnostic drive at native 1920 × 1080 on the RX 5500 XT recorded 1,999 frames. It averaged **11.11 FPS and 89.98 ms per frame**. The 99th percentile was 117.09 ms, the peak was 145.74 ms and 264 frames took at least 100 ms. GPU busy time was 98.82%. Local memory use peaked at 6,641 MiB, with a minimum of 522 MiB of headroom in the sampled window. This run includes diagnostic overhead.

### What the generated geometry reproduced

The worker finished all 638 submitted pairs of private draws. Each pair produced a reduced overview and a native-density crop. The other two families, `4438/af0c` and `674b/8607`, matched 189 and 6 nonempty overviews respectively. Neither reached the native crop. For the large-surface family `f526/61d4`, 653 observations produced 651 input packets and 623 GPU comparisons. All 15 reference samples at the center probe had inputs.

| Large-surface check | Result |
|---|---|
| Geometry within the vertex and grid limits | 459 fully projected and 101 passing after clipping, 63 failed |
| Fixed attribute bytes | 623 of 623 exact |
| All three changing attributes | 552 of 623 within tolerance, zero byte-exact draws |
| Geometry and all field checks together | 541 of 623 |
| Private raster comparisons | 302 paired trials, 298 matching overviews |
| Nonempty native crops | 70 of 302 trials |
| Native coverage | 3,977,668 accumulated pixels on each side, zero lost or added |
| Triangle masks and maximum depth | Three pixels with different masks, zero depth differences over 0.00001 |
| Matching native crops with vertex fields | 57 of 70, including 56 with matching center coverage |
| Actual full mesh work skipped | Zero verified stored or direct skips |

Only models 2, 7, 12 and 22 reached the crop. They produced 22, 21, 3 and 11 matching crops with fields respectively. Every one had a contradictory observation elsewhere. A crop can contain any surface in that part of the view. No road identity or replacement was established. The 3,748 indexed observations with live attributes still used original work.

Of the 71 field misses, 52 also failed geometry. Substituting the observed position in the diagnostic residual calculation recovered 34 of 71. The remaining 37 still missed. More accurate projection alone is unlikely to resolve every changing field.

### Where the time went

GPU timestamps covered 1,933 frames in 33 windows (96.65%). The main queue averaged 89.75 ms, including 40.46 ms of general compute and 27.49 ms of mesh work. Mesh work comprised 7.93 ms of expansion, 14.74 ms of raster, 3.32 ms of compaction and 1.51 ms of preparation. The three complete shader pairs under study represented 0.116 ms of expansion and 0.188 ms of raster. The large-surface pair alone accounted for 0.004 ms and 0.042 ms respectively. These are measured costs across the entire pairs. Any replacement still has to transform vertices and rasterize triangles. Broader coverage of expensive pairs is essential for measurable frame-time gains.

## Test 53 implementation

[Diagnostic guide](../dev/test53/README.md) · [Runtime patch](../dev/test53/runtime.patch) · [Build manifest](../dev/test53/build.json)

- Bind a frozen model and its own R16 indices to a native vertex shader. Supply only the current transform and model constants to the generated draw. Independently bind the retired original positions, fields and indices through a second pipeline. Reject mismatched topology before submission.
- Compare perspective-interpolated values at pixels with exactly one matching triangle. Keep overlapping pixels and different triangle masks separate. Preserve maximum depth and coverage checks in both views. This private pass does not shade into the scene or remove the original expansion.
- Include moving large surfaces that failed the earlier geometry check. Report those trials separately so a matching raster cannot conceal a failed input. The worker takes at most 1,280 pairs with a bounded queue of 24.
- Compare the GPU control against four whole-draw CPU methods using higher-precision projection, stored anchors, motion before rounding and a guarded affine solve. Record gains, losses and unavailable observations. Live-coordinate substitution remains a diagnostic control.
- Track full and partial crop matches by model. Require multiple epochs and reject repeatability claims with contradictory draws, missing fields, unscored inputs, missed submissions or incomplete queued pairs. Keep the existing SharedCache, full effects and one required Diagnostic drive. Clean remains optional.
- The [first Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52710571168) passed the new geometry tests but stopped on a concurrent cache read with Windows error 5. The cache now serializes publication by key stripe and compares files in bounded chunks before replacing them. A duplicate writer keeps the existing file when every byte matches. Conversion and regular cache hits stay outside the lock. An eight-writer regression checks that an identical winner keeps its timestamp and that different or shorter data still replaces it. The original concurrent conversion test stays enabled.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52712330263) at `6e3b956c7a7a` recorded 3,810 passes, 0 failures and 79 ignored tests. The original cache test and the new concurrency regression both passed. The Windows software rasterizer verified that a frozen model at a nonzero buffer offset matched its reference after a change of origin and projection. It also caught altered fields, depth, position and indices in synthetic cases. The [Windows fixtures](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52710926578) exercised the 1,280-pair limit and rejection of incomplete evidence. The launcher verifies the archive, runtime and AMD helper against the pinned hashes. Hardware results require a new Diagnostic drive.

## Test 53 driving results

The single native 1920 × 1080 Diagnostic drive covered 179.81 seconds and 1,962 frames. PresentMon and AMD sensor coverage were complete. The drive averaged **10.91 FPS and 91.70 ms per frame**, compared with 11.11 FPS and 89.98 ms in Test 52. The 99th percentile was 118.74 ms and the peak was 229.21 ms. GPU busy time was 98.57%. Local memory peaked at 6,612 MiB with 496 MiB minimum sampled headroom. These diagnostic runs include the cost of comparing private draws.

### What happened in the native crop

Of 805 sampled large surfaces in the `f526/61d4` family, 804 had packets and 777 could be scored. All 777 completed both offscreen views, including 79 that missed the initial geometry checks. The other two families supplied 295 and 15 completed pairs. Neither reached the native crop.

| Large-surface measurement | Test 53 |
|---|---|
| Fixed attributes | 777 of 777 matched exactly |
| Matching geometry | 614 fully projected and 84 clipped |
| Geometry and all vertex fields within tolerance | 685 of 777 |
| Nonempty native crops | 80 across five models, including 19 initial geometry failures |
| Occupied pixels, accumulated across crops | 4,413,466 on each side, none lost or added |
| Different primitive masks or maximum depth | Two mask differences and one depth difference above tolerance |
| Overlapping pixels excluded from the field test | 3,501,744 (79.34%) |
| Pixels with one matching triangle | 911,720, of which 194,478 passed all three field tolerances |
| Full crop matches under the Test 53 checks | One, on model 2. Zero repeatable models |
| Fully verified stored or direct skips | Zero. 3,054 indexed observations still depended on live attributes |

Fifty-nine of the 80 crops had no comparable single-triangle pixels. Twenty more had at least one field miss. Model 2 supplied 29 nonempty crops, including the only full match. No model passed both the overview and the crop with all the required field checks. Neither road identity nor a performance gain was established.

### Choosing the next projection

The guarded affine calculation gave the strongest joint vertex result. It met the position and field requirements on 691 of 777 draws, gaining 19 and losing 13 relative to the GPU control. In the 80 crops with coverage, it gained four and lost one at the vertex stage. Those are CPU predictions. A native draw must establish how the rounded vertices interpolate. Of 78 field misses on the GPU, substituting observed positions resolved 28. The other 50 persisted.

### GPU costs

The main queue averaged 91.52 ms over 1,894 timed frames in 33 windows (96.48% coverage). General compute took 40.37 ms. Mesh work took 28.35 ms, including 8.39 ms of expansion, 14.99 ms of raster, 3.42 ms of compaction and 1.55 ms of preparation. The three complete shader pairs under test accounted for 0.160 ms of expansion and 0.223 ms of raster. These costs overstate the work eligible for replacement. Test 53 timings supply the new historical reference. The binding census reported 2,055 lost details, so binding comparisons keep the last complete Test 52 reference.

## Test 54 implementation

[Diagnostic guide](../dev/test54/README.md) · [Runtime patch](../dev/test54/runtime.patch) · [Windows manifest](../dev/test54/build.json)

- Preserve the packed native shader and the single-triangle measurements. For each nonempty large-surface crop, compare the original reference against both the packed model and a guarded affine model on private targets. Both candidates use their own saved indices.
- Reconstruct a second immutable vertex bank in memory from prior models. Reject unstable solutions, an inconsistent fourth equation, invalid poses and wrong model identities. Store local offsets and per-vertex differences from the prior projection. Transform one anchor per camera in double precision and let the vertex shader transform the remaining offsets.
- Reserve an independent fragment record for each of up to eight layers at a pixel. Join by triangle ID and facing, then compare depth and all three fields. Report overflow and duplicate triangles as incomplete. Reuse the fenced target between draws. Store only summary counts and errors in the new log.
- Break out whole-crop matches, center matches, gains, regressions and missing evidence by model. Keep the earlier vertex checks identifiable. Two distinct successful epochs and no contradictions or missing observations are required for repeated crop evidence.
- Keep the original visible draw, full effects, the existing save and the SharedCache format. A single Diagnostic drive exercises both methods. Clean remains optional. These measurements do not authorize a visible replacement or measure recovered time.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52717343772) at `232d52267755` recorded 3,816 passes, 0 failures and 79 ignored tests. The Windows software rasterizer verified two overlapping triangles with opposite winding on both the packed and affine paths, then detected altered reference fields. The [Windows report checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52717587320) exercised missing layers, invalid combinations of counts and per-model repeatability. The launcher verifies the runtime archive, executable and AMD helper against the pinned hashes. Hardware results require a new Diagnostic drive.

## Test 54 driving results

The December 30 Diagnostic capture on the RX 5500 XT covered 1,974 frames over 179.85 seconds at native 1920 × 1080. PresentMon measured 10.97 FPS, 91.15 ms mean frame time, 118.60 ms at the 99th percentile and 163.57 ms at the slowest frame. Of those frames, 338 took at least 100 ms. GPU busy time reached 98.85%. Local memory peaked at 6,604 MiB with a minimum 505 MiB of headroom. This drive included the extra work of comparing offscreen draws.

### What the saved models reproduced

Of 721 scored large-surface draws, 82 covered the selected 320 × 180 native-density crop. The other 639 had no pixels there. Both candidates covered all 4,539,889 reference pixel observations across the 82 draws, with no lost or added pixels, depth failures or layer overflow. Matching occupancy hid differences in which faces covered a pixel and what values they produced.

| Result across the 82 crops | Packed | Affine |
|---|---:|---:|
| Pixels with a triangle or facing mismatch | 2 | 3 |
| Matched pixels with multiple layers | 4,151,105 | 4,151,104 |
| Matched individual fragments | 8,690,992 | 8,690,990 |
| Within tolerance on all three fields | 1,691,459 (19.46%) | 1,425,622 (16.40%) |
| All three fields bit-exact | 3,673 | 647 |
| Complete crops passing every check | 0 | 0 |

The fragment counts equal the number of matched pixels plus one for each multilayer pixel. Each matched multilayer pixel therefore had exactly two layers. Winding and scene identity need independent evidence. The crop is measured before scene occlusion.

The stored index path used live attributes in 3,963 observations. None of 50,562 source attempts yielded a verified key. The separate direct-vertex counter recorded 3,983 command skips. The direct receipt file was empty, so it verified none individually. The stored geometry path recorded zero dispatch replays. No road replacement or time recovered was demonstrated.

### Where a replacement might matter

Main queue timing covered 1,906 frames in 33 windows (96.56%). The queue averaged 91.01 ms, including 40.76 ms of general compute and 28.18 ms of mesh work. The latter comprised 8.22 ms of expansion, 15.05 ms of raster, 3.35 ms of compaction and 1.56 ms of preparation. The three current model families accounted for 0.137 ms of expansion and 0.205 ms of raster. The large-surface pair alone used 0.00275 ms of expansion.

Within the marked drive, only one of 5,225 sampled single-group outputs fell into the exact class. That sample belonged to `ff2afa5e9a460ff0 / 3084ebdc38f9b9ec`. Its 68 samples also included 45 position-only changes, 19 changes to both position and attributes and three new shapes. The entire pair averaged 0.453 ms of expansion and 0.520 ms of raster. Any eligible subset would cover only part of that workload. These observations motivated a separate investigation of indirect draws. Program times use Test 54 as the reference. Binding comparisons retain the last complete Test 52 reference because the Test 54 census lost 2,741 details.

## Test 55 implementation

[Diagnostic guide](../dev/test55/README.md) · [Runtime patch](../dev/test55/runtime.patch) · [Windows manifest](../dev/test55/build.json)

- Compare each active crop against an independent repeat of the reference. Require identical coverage, triangle identity, facing and field bits, plus the existing depth tolerance. Repeat failures, missing inputs, empty crops and overflow remain visible.
- Cross the saved model's field values with live positions and vice versa. Compare per-axis tolerance counts on common geometry to distinguish vertex-field errors from position-dependent interpolation. Count opposite-facing pairs separately.
- Test a third generated surface method. The vertex shader transforms the saved model and passes only its stored field differences. The pixel shader reconstructs projected X, Y and W from the native pixel center, viewport origin and reciprocal W. The worker uses two fenced batches, retaining one reference and reusing three readback slots. Only comparison counts enter the new surface log.
- Extend the motion experiment to verified single-group indirect draws. A separate bounded bank records the first observed shape and attributes within a pass. It predicts held-out vertices on later observations using three or four observed anchors. The report checks both observation IDs against the proof and descriptor records within the marked interval. It separates shape-only matches, missing observations, input risks and failed predictions.
- Rank measured expansion by shader pair with raster time alongside it. Preserve mesh-only timings separately. Whole-pair cost can include dynamic objects and unrelated draws. A post-expansion match cannot authorize a skip by itself.
- Use the same SharedCache format, visible rendering and full effects. One Diagnostic drive tests all methods. Clean remains optional.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52732077283) at `5ac4f8935877` recorded 3,817 passes, 0 failures and 79 ignored tests. The Windows software rasterizer exercised opposite-facing overlap, an altered field, a shifted position and the absence of an affine bank. [Report tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52732517459) covered independent reference repeats, failed and missing evidence, distinct observation epochs and timing joins. The manifest pins the runtime archive, executable and AMD helper by SHA-256. Hardware validation requires a new Diagnostic drive.

## Test 55 driving results

The RX 5500 XT diagnostic drive recorded 1,951 frames over 179.87 seconds at native 1920 × 1080. The drive averaged **10.84 FPS and 92.24 ms per frame**. P99 reached 115.69 ms, the peak was 128.78 ms and the slowest 1% averaged 8.4 FPS. GPU busy time reached 99.04%. Local memory peaked at 6,594 MiB with 504 MiB of minimum budget headroom. The run included diagnostic overhead.

GPU timing covered 1,879 frames in 33 windows (96.26%). The main queue averaged 91.95 ms. General compute accounted for 40.86 ms. The 29.37 ms of mesh work included 8.78 ms for expansion, 15.45 ms for rasterization, 3.53 ms for compaction and 1.62 ms for preparation. Replacing expansion on a particular draw cannot be credited with that draw's raster time or any unrelated compute.

The local index buffer passed the binding and width checks on 1,030 sampled commands. None of 52,074 source attempts yielded a verified full key. The direct-vertex counter reported 4,016 skips but the separate direct receipt log was empty. **Full stored geometry replays remained at zero.** No verified road replacement or frame time saving was measured.

### Surface comparison

In 918 scored moving observations of the large-surface candidate, 80 crops contained geometry. An independent reference draw reproduced all 7,920,116 compared fragments exactly. The packed model missed geometry on three crops. On the remaining 77 crops, the methods shared 7,690,687 comparable fragments.

| Method | Fragments within tolerance | Complete crops matched |
|---|---:|---:|
| Stored positions and fields | 25.65% | 0 |
| Original positions with generated fields | 77.85% | 4 |
| Generated positions with original fields | 27.15% | 0 |
| Pixel-center reconstruction | 0% | 0 |

Original positions helped more than original fields. Neither substitution restored 73 of the 77 crops. The pixel-center formula failed even the W comparison. The earlier synthetic case used a constant W of one and could not distinguish the two scaling conventions. A new test needs varying W and an independent control that bypasses pixel-center reconstruction.

### Indirect draws

Of 5,423 single-group samples in the marked drive, none were exact repeats. Of 1,700 timed indirect observations, 1,005 had a matching motion record. Only 29 comparisons shared shape and attributes with a prior sample and had usable motion evidence. The earlier predictor used four live anchors from the current expansion. It passed 24 comparisons covering 584 held-out vertices. No comparison was bit-exact.

| Shader pair by mesh prefix | Passed / compared | Whole pair expansion per frame | Whole pair raster per frame |
|---|---:|---:|---:|
| 674b | 13 / 15 | 0.00223 ms | 0.00214 ms |
| e2bf | 9 / 9 | 0.00573 ms | 0.02625 ms |
| 0f50 | 2 / 2 | 0.03709 ms | 0.07400 ms |
| ff2a | 0 / 3 | 0.52456 ms | 0.51993 ms |

The same two CPU input records recurred in all 24 comparisons from 674b and e2bf. Two 674b predictions failed the coordinate tolerance even though their screen error rounded up to only 0.001 pixels. The more expensive ff2a pair missed by up to 36.109 pixels. These measurements motivated a small independent reconstruction test on the two better-supported families. Their combined expansion time is only 0.00796 ms per frame, even before filtering for eligible draws.

## Test 56 implementation

[Diagnostic guide](../dev/test56/README.md) · [Runtime patch](../dev/test56/runtime.patch) · [Windows manifest](../dev/test56/build.json)

### Indirect reconstruction before expansion

1. Use a complete root-slot 3 snapshot, a CPU snapshot at table 1 dword 16 and the shader pair to find a prior model. Freeze the selection when recording. Leave complete source verification independent.
2. Learn only from verified, retired single-group observations in the manual window. Pack referenced vertices and attributes in compact order and encode triangle indices as R16. Limit the private bank to 256 immutable slots for this process. Retire conflicting keys without recycling storage used by outstanding GPU work.
3. Collect the 64-byte object and 480-byte camera views in retained list buffers. Add the e2bf pair at table 1 dwords 24 and 32. Use the existing 674b sites at 32 and 40. Dispatch into private scratch before the original expansion. A separate receipt checks the input ID, model number and vertex count.
4. Compare the result against the retired original. Require the same pass, shape, attributes and indices, moving vertices, coordinate and clip agreement, projection of all vertices, at most 0.25 pixel error and at most 0.00001 normalized depth error. Check coverage, winding and depth on a 32 × 18 grid and at the lower-center probe. Separate matches with sampled coverage from matches with no sampled hits.
5. Test high-precision homogeneous and affine transforms separately. Join observations to the original model across verified recording windows. Report missing data, conflicting results, unresolved input risks and repeated matches by model. Keep the original dispatch and draw in all cases.

### Perspective investigation

Use the earlier private native-density crop and four fenced batches, retaining the reference while reusing three readback slots. Compare multiplication and division by the pixel shader's W input against explicit interpolation of projected coordinates. Test a generated model using interpolated W with pixel-center X and Y. Live-only controls isolate interpolation from model errors. Only generated methods receive generated credit. The software D3D12 fixture exercises different camera positions, clip W values of 2, 4 and 8, nonuniform fields and a deliberate error in the live data.

This diagnostic retains the existing SharedCache format, full effects and optional Clean mode. Program timings use Test 55. Binding comparisons use the last complete Test 52 reference because the Test 55 census lost 2,239 details. The new private bank does not persist between launches. Green highlighting, confirmed road identity, complete input verification and visible replay remain pending.

The [Windows x64 native run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52738485445) at `cdcd7574019f` recorded 3,820 passes, 0 failures and 79 ignored tests. Software D3D12 exercised all four buffer slots with 24-, 48- and 64-byte vertices and tested changing clip W under camera motion. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52738485556), [Windows report tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52738930562) and [cache verification](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52738930573) passed. The manifest records the archive, executable and AMD helper hashes for staging. The RX 5500 XT results still require a Diagnostic drive.

## Test 56 driving results

The December 30, 2026 Diagnostic drive used native build `cdcd7574019f` on the RX 5500 XT at 1920 × 1080. The marked capture spanned 179.883 seconds with 1,987 presents. It averaged **11.04 FPS and 90.57 ms per frame**. The slowest 1% averaged 8.23 FPS, P99 was 117.02 ms and minimum local memory headroom was 489 MiB. The run included diagnostic overhead.

GPU timing covered 1,915 frames in 33 windows (96.33%). The main queue averaged 90.30 ms. General compute used 40.39 ms. Mesh work used 28.10 ms, including 8.16 ms of expansion, 15.02 ms of rasterization, 3.37 ms of compaction and 1.56 ms of preparation. The two indirect families together used 0.00533 ms of expansion per timed frame across all their draws. No frame-time saving was measured.

**Full live stored replays remained at zero.** The marked window recorded 3,674 cached-index commands with live attributes and 3,690 direct-vertex skips. These counters can overlap. The direct receipt log was empty. None of 52,085 source attempts yielded a verified full key. No road identity was confirmed.

### Predictions chosen before mesh expansion

Patrick chose a stored model at command recording, then generated an independent vertex stream before the ordinary expansion. The comparison used retired data from the original draw. The table counts distinct predictions, including repeated observations of one model.

| Mesh prefix | Linked | Moving comparisons | Passed | Passed with grid hits | Repeated models with hits |
|---|---:|---:|---:|---:|---:|
| 674b | 46 | 46 | 45 | 0 | 0 |
| e2bf | 21 | 20 | 13 | 5 | 1 |

All 66 moving comparisons had a GPU stamp. The remaining linked draw conflicted with its stored model. None of the 58 passing comparisons was bit-exact. Five models passed repeatedly without a recorded contradiction. Every linked prediction retained a descriptor warning at one or both endpoints.

- Model 7 in 674b passed all 40 moving observations. None of its triangles hit the 32 × 18 grid or the additional probe. This leaves pixel coverage untested.
- Model 5 in e2bf contained 111 vertices and 98 triangles. It was learned in epoch 4699 and passed in epochs 4705 and 4710 with two covered grid locations each. The reported maximum screen error was 0.001 pixels on each observation. One surveyed view was missing at epoch 4705. Model 32 in the same family missed by up to 35.54 pixels.

The model numbers identify private slots within one launch. A future drive can assign different numbers. The coarse grid cannot establish complete coverage or the behavior of interpolated fields.

### Separate large-surface check

The independent repeat matched on all 90 occupied crops. Generated geometry missed two. Of 8,934,599 fragments in the remaining 88 comparable crops, the packed method matched 1,456,697 fields within tolerance and the split method matched 1,465,471. The live split control matched 8,807,956. The two generated methods each completed one crop for model 22. Neither repeated or passed at the probe. This offscreen result belongs to a different shader pair and cannot supply missing evidence for either indirect model.

## Test 57 implementation

[Diagnostic guide](../dev/test57/README.md) · [Runtime patch](../dev/test57/runtime.patch) · [Windows manifest](../dev/test57/build.json)

- Increase sampling for e2bf and 674b while retaining the existing queue, readback and model limits. Keep the original expansion and draw. Save the pass and ordered root-constant comparison against the selected seed before expansion. Record shader hazards and missing inputs independently.
- Compare the object's first 64 bytes from the pose packet with a separate descriptor read when available. Test both orientations of the object basis on moving models with a changed basis. Score these extra predictions after retirement and keep them separate from the frozen selection.
- Compare each indexed triangle of the stamped GPU prediction with its reference at native pixel centers on the retirement worker. Use eight subpixel bits, a top-left coverage rule and a normalized depth tolerance of 0.00001. For a finite float field, compare perspective interpolation with tolerance `0.00001 × max(1, abs(reference))`. Report unknown fields, lost and added samples, facing changes and depth errors. A limit of 1,048,576 bounding-box samples per observation discards partial results on overflow.
- Join source, pose, geometry, descriptor and pixel observations by input ID, epoch, shader pair and model within verified capture windows. Count repeated covered predictions only across distinct epochs. Expose the overlap with the pass and constants filter, including failures the filter retained. This software comparison cannot verify material shader behavior or occlusion. The renderer never uses these scores to skip a draw.
- Preserve SharedCache, full effects, native 1080p, the eight-minute opening capture and one three-minute manual drive. Test 56 supplies both program timings and binding comparisons because its binding census reported no lost details.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52743503104) at `2459ba99b9c3` recorded **3,825 passes, 0 failures and 79 ignored tests**. The five new tests covered constant and pass changes, orientation changes, both vertex strides, perspective interpolation, winding, depth, shared edges, blank samples and budget limits. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52743503041), [cache verification](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52744003914) and the [Windows report tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52744537892) passed. The report scripts reuse the same validated record set for each capture. Hardware evidence still requires a Diagnostic drive.

## Test 57 driving results

The December 30 Diagnostic ran build `2459ba99b9c3` on the RX 5500 XT at native 1920 × 1080. The marked drive captured 2,004 presents over 179.813 seconds. The automatic opening window includes loading and is excluded from this comparison.

| Marked drive | Average FPS | Slowest 1% FPS | P99 frame time | Longest frame | Frames at least 100 ms | Minimum VRAM headroom |
|---|---:|---:|---:|---:|---:|---:|
| Test 56 | 11.04 | 8.23 | 117.02 ms | 132.84 ms | 288 | 489 MiB |
| Test 57 | 11.14 | 7.98 | 116.23 ms | 175.14 ms | 169 | 519 MiB |

The small average change and mixed tail results do not establish a speedup. GPU busy reached 99.05% on average. The GPU timer covered 1,994 frames in 34 windows (99.45%) with no lost marks. Of 89.65 ms per timed frame on the main queue, compute accounted for 40.71 ms, mesh work for 27.44 ms and conventional draws for 13.17 ms. Mesh expansion took 7.95 ms overall. The two families below accounted for just 0.00610 ms of expansion across all their draws.

### What the pixel check changed

| Mesh prefix | Moving GPU predictions | Empty | Over budget | With coverage | Matched | Failed despite passing coarse checks |
|---|---:|---:|---:|---:|---:|---:|
| 674b | 51 | 8 | 0 | 43 | 37 | 5 |
| e2bf | 102 | 19 | 2 | 81 | 35 | 12 |

Of 124 observations with coverage, **72 matched and 52 failed**. All 43 covered 674b observations had missed the coarse grid. The two e2bf models with repeated error-free coverage were model 5 (34,636 common samples, three epochs) and model 35 (936 samples, two epochs). Neither repeated through the pass and constants filter.

The e2bf object basis changed on 36 moving predictions across seven models. Translation missed the position tolerances on all 36. Recomputing positions on the CPU using rows of the object matrix recovered all 36, while the column calculation recovered none. Of these draws, 34 finished the pixel comparison and two exceeded its work limit. The 34 accounted for all 91,170 lost samples and all 87,418 depth mismatches in e2bf. The CPU result established a position match only. The 17 coarse passes that failed at pixel centers were all on unchanged bases.

### Remaining limits

- All 157 linked draws, including four model conflicts, retained a table warning. The filter admitted ten links and excluded 106 otherwise passing vertex predictions. No verified full input key emerged from 53,333 source attempts. Patrick recorded zero full stored skips, 2,463 cached-index commands with live attributes and 3,600 direct-vertex skips. The latter two counters can overlap. The direct receipt file was empty.
- On the separate large-surface test, 81 comparable crops contained 8,722,091 fragments. The generated split method matched 1,764,395 within tolerance and the live split control matched 8,587,285. No generated method completed a full match. No road identity was confirmed.
- Compute programs `39f0` and `8bbc` cost 6.899 and 3.127 ms per timed frame. All 14 previously unresolved binding sites were sampled again. None resolved fully. The binding census had no lost detail, so Test 58 uses Test 57 for both timing and binding comparisons. Neither program has evidence supporting removal.

## Test 58 implementation

[Diagnostic guide](../dev/test58/README.md) · [Runtime patch](../dev/test58/runtime.patch) · [Windows manifest](../dev/test58/build.json)

Test 58 compares full object transforms with translation alone for both indirect families. The unchanged bases provide a control for regressions. The previous lookup selects one immutable model before expansion. The additional calculation inverts the seed camera and object transforms to store object-space coordinates. The GPU applies the current object rows and camera, preserving homogeneous W.

- Both GPU predictions run in one dispatch. Up to 128 extra positions fit in bytes 6144 through 8191 of the existing private buffer, between the largest eligible vertex stream and the shared indices. A separate receipt checks the draw, method, model and vertex count. No extra GPU allocation, readback or dispatch is needed for the second prediction.
- The retirement worker also projects the object-space points in double precision. It checks geometry, depth, coverage, facing and interpolated fields against the original draw, with the same tolerances and per-comparison work limit as Test 57. A CPU match cannot replace a GPU result.
- The report joins both observations by draw and model. It counts a win or loss only when both methods completed a comparison with the same reference coverage. It separates changes in orientation, missing evidence, repeated matches and input warnings. A failed translation alone cannot disqualify the new method.
- Original rendering remains active. These private comparisons do not authorize live replay or estimate a performance gain. The shared cache identity, native 1080p settings, automatic eight-minute opening capture and three-minute checkpoint drive are unchanged.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52753675172) at `45967301259a` recorded **3,828 passes, 0 failures and 79 ignored tests**. The software D3D12 test exercised both position streams through the last of 128 vertices at strides of 24 and 48 bytes. It also verified the original attributes, shared indices and separate receipts. The native fixtures exercised rotation, translation, homogeneous scale, singular matrices and damaged results. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52753675168), [cache verification](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52753861501) and [Windows report tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52753861496) passed. The RX 5500 XT result still requires a Diagnostic drive.

## Test 58 driving results

The December 30 Diagnostic drive ran build `45967301259a` on the RX 5500 XT at native 1920 × 1080 with full effects. The manual capture was complete, with 1,996 presents over 179.86 seconds. The automatic opening segment is excluded.

| Marked drive | Average FPS | Slowest 1% FPS | P99 frame time | Longest frame | Frames at least 100 ms | Minimum VRAM headroom |
|---|---:|---:|---:|---:|---:|---:|
| Test 57 | 11.14 | 7.98 | 116.23 ms | 175.14 ms | 169 | 519 MiB |
| Test 58 | 11.09 | 8.55 | 112.35 ms | 155.94 ms | 231 | 501 MiB |

The mean was 90.15 ms and GPU busy averaged 99.05%. The slowest 1% improved, but more frames reached 100 ms. These two drives do not establish a speedup. GPU timing covered 1,924 frames in 33 windows (96.39%). The main queue averaged 89.88 ms per timed frame. Compute used 40.52 ms, mesh work 27.50 ms and conventional draws 13.32 ms.

### Rotation and field agreement

Both predictions used the same earlier model. Only draws with two completed, covered comparisons and equal reference coverage enter this table. A win means only the full object transform matched. A loss means only translation matched.

| Mesh prefix and orientation | Paired | Translation matched | Full transform matched | Wins | Losses |
|---|---:|---:|---:|---:|---:|
| e2bf, changed basis | 24 | 0 | 17 | 17 | 0 |
| e2bf, unchanged basis | 51 | 38 | 38 | 2 | 2 |
| 674b, unchanged basis | 6 | 6 | 5 | 0 | 1 |

Applying a rule after the drive that uses the full transform only on changed bases gives 61 matches out of 81, versus 60 for the full transform and 44 for translation. This is a retrospective comparison. The recorded pose is available to the analysis worker after the draw.

- Across all 102 marked e2bf predictions, 20 were empty and one exceeded the work limit. Of 81 with coverage, 58 matched. All 23 failures disagreed on interpolated fields despite byte-identical vertex fields. There were 11,890 field mismatches among 656,268 common samples, with zero facing or depth mismatches. Three of the 23 also differed in coverage, losing seven samples and adding seven in total. Models 26 and 13 accounted for 9,398 field mismatches.
- For 674b, all 36 invalid full transforms belonged to model 12. None had a packed object-space seed. Their translation results included 28 matches, four failures and four empty observations. The Test 58 logs cannot distinguish a rejected matrix from an unrepresentable coordinate.
- Both families retained input warnings on all 144 predictions. Combined expansion for the two entire shader pairs cost 0.00711 ms per timed frame. Even complete reuse here would leave most of the frame time unchanged.
- No full input key was verified in 53,664 attempts. The marked window counted zero full stored skips, 3,777 cached-index commands with live attributes and 3,796 direct-vertex skips. These last two counters can overlap. The direct receipt log was empty. On the separate large-surface check the generated split method matched 1,676,312 of 7,920,775 comparable fragments versus 7,849,202 for the live split control. No generated method matched a complete crop or confirmed a road.

### Compute capture

Programs `39f0` and `8bbc` used 6.863 and 3.143 ms per timed frame. A cumulative loss of 378 details caused the old report to suppress all binding counts. The surviving binding rows agree with the inventory and the separate event counts on all 14 tracked sites. Each site had 60 samples, for 840 total. Of those, 132 and 362 respectively were placed event images. Seven sites also had resolved samples for other shapes. No tracked shape was fully resolved. The aggregate loss counter does not identify which events were lost.

## Test 59 implementation

[Diagnostic guide](../dev/test59/README.md) · [Runtime patch](../dev/test59/runtime.patch) · [Windows manifest](../dev/test59/build.json)

- Evaluate two perspective interpolation planes for the same common pixel centers in the existing retirement loop. One uses the original eight-bit subpixel grid. The other uses screen coordinates before rounding. Keep coverage, depth, winding, field tolerances and the per-draw work limit fixed. Count failures unique to each method and failures shared by both. A degenerate plane or unstable denominator leaves the alternate sample unscored.
- Keep the original object inverse when it passes. If it fails, subtract the translation multiplied by homogeneous W and solve the linear 3 × 3 transform in double precision. Apply the condition check to that linear part. Reject singular transforms and unrepresentable coordinates. Record the path at both ends of the prediction. This tests a possible explanation for the missing 674b seed.
- Compare the fixed orientation rule on paired draws with verified pose observations. Report original and alternate matches by model and segment. Keep source warnings independent. No comparison authorizes live replay, changes the displayed image or claims time saved.
- Preserve internally consistent binding counts as partial whenever the census reports loss. Separate event count agreement from completeness and block full-resolution claims on partial data. Increase the bounded event queue from 4,096 to 5,120 entries and record losses at the sampling limit, full channel and graph reset. A disconnected sender warns once. Keep Test 57 as the lossless binding reference and use Test 58 for the overall timing report.
- Keep the shared shader cache identity, the verified Test 58 discovery index, native 1080p, full effects, the automatic eight-minute capture and the three-minute manual drive.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52762464984) at `abf9b74baad9` recorded **3,832 passes, 0 failures and 79 ignored tests**. Native tests covered translation with rotation, scale and varying W, opposite interpolation outcomes, unknown fields, work limits and loss accounting. The existing software D3D12 test also passed. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52762464962), [cache verification](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52762627637) and [Windows report tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52762627853) passed. The next measurement is one Diagnostic drive on the RX 5500 XT.

## Test 59 driving results

On December 30 the RX 5500 XT 8 GB completed the marked three-minute drive with build `abf9b74baad9` at native 1920 × 1080 and full effects. The manual capture contained 1,992 complete frame intervals over 179.84 seconds with no PresentMon gaps. The opening capture had a gap in the native samples and is excluded.

| Diagnostic drive | Average FPS | Slowest 1% FPS | P99 frame time | Longest frame | Frames ≥100 ms | Minimum VRAM headroom |
|---|---:|---:|---:|---:|---:|---:|
| Test 58 | 11.09 | 8.55 | 112.35 ms | 155.94 ms | 231 | 501 MiB |
| Test 59 | 11.07 | 8.15 | 115.13 ms | 150.61 ms | 256 | 474 MiB |

Mean frame time was 90.33 ms, GPU busy time averaged 99% and peak local memory use reached 6,576 MiB. The two averages are effectively unchanged. This drive measures the diagnostic workload. The pipeline counter reached 630 shader errors in the first 26 seconds of native logging and then stopped increasing. The manual runtime summary recorded no panic or device loss.

### Progress toward local road geometry

- The local archive started with 16,384 records, added 5,955 and found 21 byte matches against earlier geometry. One archive check reproduced depth on a private target after the original work. The marked drive used cached indices with live attributes 3,504 times. The separate direct-vertex counter recorded 3,788 skips and can overlap those uses. No individual direct receipt was available.
- The full input check found **zero verified keys in 52,767 attempts**. The breakdown was 39 descriptor-table rejections, 39,623 guarded inputs and 13,105 attempts at the sampling limit. The marked drive recorded **zero complete stored replacements**. A comparison after the original mesh is produced cannot establish an early replacement.
- The surface scan found 183 candidate patches including startup. The `f526/61d4` pair supplied 174. Its largest candidate covered an estimated 315,187 pixels before occlusion. No candidate established road identity. The entire pair averaged 0.00542 ms of expansion and 0.04098 ms of raster work per timed frame. These costs include unrelated uses of the pair.
- At the lower-center point, the strict vertex check found 17 reference hits. Ten failed on positions and seven on attributes. The separate raster test checks a 320 × 180 region around that point. Of 764 moving predictions, 678 left the region empty. The remaining **86 crops came from six model slots**. The independent reference repeat matched all 8,834,832 fragments exactly.
- Of 4,759,447 reference pixel observations, 4,075,385 had more than one layer. The extra fragment count equals the number of multilayer pixels, so every overlap had two layers. None had opposite winding. The previous checks could accept depth values within tolerance even if the order changed.

| Surface slot in Test 59 | Nonempty crops | Matched geometry across methods | Generated split fields within tolerance | Comparable fragments |
|---|---:|---:|---:|---:|
| 2 | 24 | 23 | 514,692 | 2,562,017 |
| 7 | 24 | 24 | 582,537 | 2,609,259 |
| 12 | 18 | 18 | 269,223 | 1,599,739 |
| 22 | 11 | 10 | 280,455 | 1,152,000 |
| 37 | 4 | 4 | 91,154 | 230,400 |
| 117 | 5 | 5 | 14,425 | 562,577 |
| **Total** | **86** | **84** | **1,752,486** | **8,715,992** |

Across the same 84 crops, the generated split calculation matched **20.11%** of the tested fragment values. The control using live vertex data matched 8,510,859 (**97.65%**). No generated method matched every required field and layer across a complete crop. The six slots describe a small, selected sample. They cannot measure the fraction of the road network generated.

### Indirect mesh and compute checks

Of 168 moving indirect predictions, 40 had empty coverage and one exceeded the work limit. All 168 retained input warnings. The relative inverse supplied a usable seed for 39 predictions on the `674b` family. All 48 predictions in that family now had a valid packed transform.

| Indirect family | Covered comparisons | Original rounding matched | Unrounded matched | Recovered | Regressed |
|---|---:|---:|---:|---:|---:|
| 674b | 33 | 29 | 3 | 1 | 27 |
| e2bf | 94 | 69 | 52 | 10 | 27 |
| **Total** | **127** | **98** | **55** | **11** | **54** |

Unrounded interpolation reduced the total number of sample errors on `e2bf` but spread them over more draws. Keep the original calculation. On 123 paired comparisons the orientation rule matched 99, the full transform 97 and translation 84. The rule used pose evidence available after the draw.

GPU timestamps covered 1,927 frames in 33 windows (96.69%) with zero lost marks. Of 90.19 ms per timed main-queue frame, general compute used 40.78 ms, mesh work 27.69 ms and conventional draws 13.05 ms. Mesh expansion accounted for 8.16 ms of the mesh time. The binding census recorded no lost detail. All 14 tracked sites had matching counts across the two reports, with 901 samples and 532 placed event images. None was fully resolved. The two main programs cost 6.929 and 2.991 ms. Use Test 59 for the next timing and binding comparisons.

## Test 60 implementation

[Diagnostic guide](../dev/test60/README.md) · [Runtime patch](../dev/test60/runtime.patch) · [Windows manifest](../dev/test60/build.json)

Test 60 isolates the geometry needed for a local depth draw. A reliable depth result would narrow the remaining problem to identifying the visible surface, validating its inputs before drawing and reproducing the material and changing fields. This experiment leaves the original scene and effects active.

1. Build an independent position stream from previously saved surface models. Each slot contains up to 128 homogeneous positions at 16 bytes per vertex and up to 384 unsigned 16-bit indices. Other layouts receive empty slots. The private bank adds at most 1.375 MiB to the uploaded data. The original bank remains available for comparison.
2. After the existing reference and controls finish, project the compact stream with the current camera and translation. The shader reads only its model slot and pose. The worker checks the stored indices against the reference before submission. This check and the draw run after retirement, so the experiment cannot skip original work.
3. Compare the same native-density crop, matching layers by primitive and winding independently of GPU write order. Check coverage, depth within 0.00001 and every pairwise depth ordering, including ties. Count bit-exact depth separately. Keep exact ties, close layers and wider separations separate. Do not infer which layer the scene displays.
4. Measure the absolute Z component of each normalized triangle normal in the stored frame. Treat values of at least 0.94 as a slope hypothesis. Count degenerate or unrepresentable faces as unknown. The point at pixel (960, 821) qualifies only when all its layers align and the entire crop passes the geometry checks. A flat surface could also be a roof, water or other geometry.
5. Link every result to the device, model, original crop and independent repeat. Require at least two distinct epochs and no missing or contradictory observations for a repeated result. The report records unavailable and rejected observations. Nothing in this test enables live replacement, changes the shader cache identity or attributes a frame-time saving.

### How to interpret the drive

If a model repeatedly matches at the probe with unchanged layer order, test it against actual scene visibility and material inputs before considering replacement. If ordering changes inside the depth tolerance, investigate the projection and depth precision. If the broad surfaces consistently fail the slope or repeat checks, expand the search beyond this shader pair. The final goal requires an independently verified local draw that can replace the original before mesh expansion and fall back when its inputs change.

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52768525200) at `7e1d29941312` recorded **3,834 passes, zero failures and 79 ignored tests**. Synthetic tests covered stride isolation, invalid geometry, slopes and hidden layer order changes within depth tolerance. The software D3D12 checks exercised the compact bank, repeated overlapping triangles, changed live fields and a deliberately changed reference depth. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52768524967), [cache validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52768772498) and [Windows reporting tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52768772394) passed. The next evidence comes from one Diagnostic drive on the RX 5500 XT.

## Test 60 driving results

The December 30 Diagnostic capture used Windows build `7e1d29941312`, Patrick Unified, native 1920 × 1080 and full effects. The marked drive completed with both AMD and presentation coverage. The opening capture had a gap and is excluded. Use the marked window for comparisons.

| Marked drive | Result |
|---|---:|
| Presentation intervals | 1,955 across 179.798 s |
| Average | 10.87 FPS (92.016 ms) |
| Slowest 1% | 8.55 FPS |
| 99th percentile and longest interval | 111.61 ms and 157.64 ms |
| Intervals at least 100 ms | 370 |
| GPU busy time as a fraction of frame time | 99.08% |
| Minimum local budget headroom | 396 MiB |

Test 59 averaged 11.07 FPS. This single pair of Diagnostic drives cannot isolate the effect of the depth test.

### Road candidates

Patrick saved 6,066 newly tagged records for the session, including startup. The local chart store passed its integrity checks. Nine shader pairs contributed 181 candidate charts. One pair, `f5267481806849cf/61d47169dce53a3b`, contributed 162. A chart is a projected piece of connected geometry. Neither the chart count nor the model count measures road coverage.

The private local draw for that pair had 903 scored moving observations across 50 slots and four unscored observations. Of those 903, 823 had empty lower-center crops. Six slots contributed the remaining 80, all with usable comparisons. The point check at (960, 821) also requires every matched layer there to be approximately horizontal in the stored model.

| Model slot | Full geometry / nonempty | Bit-exact depth on a full match | Passing point / point present |
|---|---:|---:|---:|
| 2 | 22 / 22 | 0 | 20 / 20 |
| 7 | 18 / 18 | 0 | 17 / 17 |
| 12 | 13 / 13 | 0 | 12 / 12 |
| 22 | 9 / 9 | 1 | 8 / 8 |
| 37 | 14 / 14 | 1 | 13 / 13 |
| 117 | 3 / 4 | 0 | 2 / 3 |
| **Total** | **79 / 80** | **2** | **72 / 73** |

The 4,258,376 reference pixels had no coverage loss or additions. One pixel on slot 117 disagreed on face matching at epoch 6731. There were no depth errors beyond 0.00001 or ordering errors among comparable layers. All 3,200,512 multilayer pixels had a reference depth range above that tolerance. The drive leaves close and tied depths untested. All 129 layers at the probe passed the slope check. Slots 2, 12, 22 and 37 met the repeated point criterion. Slot 7 had an unscored observation. No model repeatedly reproduced exact depth.

The changing vertex fields remain a separate blocker. Across the 79 matching crops, the generated split calculation matched 1,577,309 of 7,363,484 comparable fragments (21.42%). Using the original vertex data matched 7,321,534 (99.43%). **Zero generated crops passed every required field.** The private depth result alone cannot identify the road or supply its material.

### Guardrails and remaining emulation

Test 60 had no dedicated guardrail classifier or confirmed guardrail replacement. For the marked drive, 54,283 source checks yielded 40,885 guarded inputs, 13,357 limited attempts and 41 table cases. None supplied a verified source key. There were 3,888 uses of cached indices with live attributes across 23 shader pairs, none on the main surface pair. Patrick verified **zero complete dispatch replacements** for either asset type. No saved time is assigned.

GPU timestamps covered 1,891 frames in 33 windows (96.68%) with zero lost marks. The main queue averaged 91.68 ms. General compute took 40.71 ms and conventional draws took 13.34 ms. Mesh work took 29.18 ms, including 8.68 ms of expansion, 15.35 ms of rasterization, 3.52 ms of compaction and 1.63 ms of preparation.

All uses of the leading surface pair together cost 0.00525 ms in expansion and 0.04682 ms in rasterization per timed frame. Eight of the nine session candidate pairs had manual timing. Counting each of those pairs once gives 0.18287 ms of expansion. Those timings include unrelated draws that share the shaders and omit untimed work. They cannot establish attributable road cost or recoverable time.

The binding census dropped 611 detail records when its channel filled. Counts agreed for the 14 retained sites with 882 observations and 487 placed event images. Use T60 for general timing comparisons and keep the complete T59 reference for detailed binding comparisons.

## Test 61 implementation

[Diagnostic guide](../dev/test61/README.md) · [Runtime patch](../dev/test61/runtime.patch) · [Windows manifest](../dev/test61/build.json)

### Original samples for road candidates

The renderer pairs a sampled 64-byte-stride surface with its queued reconstruction on the same graphics list. It checks the input ID, epoch, shader pair, locator and result slot. Only a matching original indexed command with that same ticket and render pass can start a query. The sample timestamp comes from the body used for device scoring. Patrick leaves the original shaders, command arguments, depth state and draw order in place.

The counter brackets one original indexed draw. It avoids nesting with the existing bank survey and excludes direct replacements. A list can have up to four such queries, with up to 192 retained sets of query resources. Patrick resolves sample counts and timestamps before closing the list and reads them after the submission retires. The report contains aggregate counts and identifiers. No depth texture or vertex data is exported.

The report checks the sample against its device receipt and the independent private depth controls. It distinguishes missing queries, unmatched queries and measured zeros. Positive samples can come from anywhere in the draw. A repeated result requires the private repeat checks, a receipt for each admitted crop, no unmatched queries for that model and passing samples in at least two epochs. A positive result cannot establish which pixel survived, whether a later draw covered it, or whether the object was a road.

### Independent guardrail search

The local geometry builder examines newly tagged connected components before the central road corridor and planar fit can discard them. It clips to the viewport, requires at least two supported faces and looks for a narrow strip at least 120 pixels wide on one side. A lead must recede toward the center and show an outward horizontal reciprocal-W gradient across at least 75% of the projected area. Fences and walls can pass. Short, curved or distant sections can be missed.

The search reports counts at each step, up to 512 leads with projected bounds, and any matching local chart rows. Three existing probes keep priority. Up to two additional shader pairs get priority for a later launch within the 24-pair budget. The ranking selects what Patrick measures. It cannot enable replacement.

### Decision after the drive

If the same model repeatedly matches geometry and the original draws pass samples, establish which visible pixels and material belong to it and resolve the changing fields. If the counts are zero, inspect the render pass, draw arguments and depth state before treating that model as visible. If receipts are missing, check the command path and sampling coverage first. Check guardrail leads independently for persistent shape and placement across camera movement. Neither search authorizes skipping emulation, and both retain the original rendering path.

### Automated verification

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52777073566) at `d536d02454a5` recorded **3,837 passes, zero failures and 79 ignored tests**. New native tests covered ticket and pass mismatches, duplicate reservations, readback bounds and the distinction between a zero sample count and a skipped draw. The [shader checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52777073474), [cache checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52777322574) and [Windows script tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52777322632) passed. Synthetic cases included two positive guardrail leads, negative shapes, a 513-lead input, invalid and missing receipts, repeated observations and interrupted recording recovery. These checks establish the reporting behavior. The first T61 drive must establish actual query coverage and guardrail candidates on the RX 5500 XT.

## Test 62 implementation

[Guide](../dev/test62/README.md) · [Renderer changes](../dev/test62/runtime.patch) · [Build identity](../dev/test62/build.json)

The maintainer reported higher frame rate, better mesh detail and improved lighting in Larp-Navi using Stock Series S, 1080p FSR Quality and frame generation off. [Test 60](#test-60-driving-results) rendered native 1080p, with 10.87 FPS and 396 MiB minimum local headroom during the marked Diagnostic drive. A 1280×720 input has 44.4% of the pixels of native 1080p. Upscaling has its own cost, and mesh work need not fall with pixel count. No matched Larp-Navi timing or visual comparison is available yet.

### Renderer integration

The source reference is [kazin1898/Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a). The changes build on the Patrick Test 61 source chain. Navi's FastMesh path recomputes vertices from indices. Enabling that path globally in this version of Vodka excludes Patrick's packed asset pipeline. Test 62 keeps the original expansion and vertex layout, layout cache, discovery, local geometry generation, occlusion queries and pass-specific instrumentation. Retain the shared shader identity and check the inventory against the actual driver and inputs.

| Area | Changes for Test 62 |
|---|---|
| [Mesh scheduling](https://github.com/kazin1898/Larp-Navi/blob/eefd504ae69929e47e9a705726d6ac64a4a0a27a/crates/larp-gpu/src/mesh_emu.rs) | Group independent mesh compute work by root signature and pipeline, with original order for ties. Keep preparation, private reconstruction, index ownership and raster order unchanged. Store two stage bindings inline and cache the resident index buffer address for its resource lifetime. |
| Large mesh outputs | Adapt Navi's 12 MiB output capacity to the existing 20-slot pool, in groups of four. Each slot keeps 6,208 KiB for compact indices. The planner checks the 5% local budget ceiling, the 2 GiB reserve and the original pool limit. If unavailable, it retries the previous sizes. The full attempt costs 80 MiB more than Test 60's pool. |
| [Indirect light](https://github.com/kazin1898/Larp-Navi/blob/eefd504ae69929e47e9a705726d6ac64a4a0a27a/crates/larp-gpu/src/ambient.rs) | Scale excessive probe brightness proportionally so the cap preserves hue. Limit bright glints by the strongest channel against the room estimate and filter green and cyan spikes. Lower the estimated light share from 0.72 to 0.60 and crease strength from 1 to 0.70. Cut the probe grid from 80×45 to 64×36 and occlusion samples from 12 to 8. The smaller grid and fewer samples reduce requested work. A brightness change alone does not measure performance. |
| [Display profile](https://github.com/kazin1898/Larp-Navi/blob/eefd504ae69929e47e9a705726d6ac64a4a0a27a/launcher/LarpNaviCore.cs) | Request FSR Quality by default. Load the verified AMD upscaler from the loader directory by absolute path. Keep frame generation off. Both native and FSR modes use the same shadow policy and one-level texture reduction as Patrick. The existing shared lighting tiles support 720p and 1080p when depth and render dimensions agree. |

In Test 60, **one of 13,025** verified indirect X counts was clamped, for mesh `9bfc2a16c35cb95b` with pixel shader `8a5351822b1a4929`. The difference was 268 groups. At 14,848 bytes per group, 8 MiB fits 564 groups and 12 MiB fits 847. This is a capacity example. The sample does not prove a visible hole, identify a road or establish what caused the reported quality difference.

### Static generation and comparison rules

Keep the Test 61 checks for live sample counts, the private depth and field tests, the local asset archive and the independent guardrail search. Private raster tests retain the 1080p reference grid, even on the 720p input. Actual passing sample counts can change with internal size and cannot be compared directly across the modes. A cached index draw with live attributes, a direct vertex skip and a private comparison each test different pieces of the pipeline. Full stored replay still requires a safe pre-expansion match, the correct pose and inputs and a verified live stored draw with expansion skipped.

Test 62 records the first successful FSR dispatch and flags a skipped, failed or wrong-size call. A size message by itself could describe a fallback. Require consistent sizing and dispatch evidence, inspect frame generation counters and compare Clean runs only. The FSR profile cannot produce a native Test 60 timing delta. Option 8 uses the same PresentMon scorer on a separate running Larp-Navi process, filters by PID and application and exports only timing summaries and the clock. The external settings are user reported. No performance or image-quality parity has been established.

### Automated verification

The [Windows x64 build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52785511992) at `ea972d8ae7df` recorded **3,840 passed, 0 failed and 79 ignored**. It tested mesh ordering, binding spill order, pool limits and shared lighting footprints. [Shader compilation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52785512023) passed. [Windows launcher checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52786359792) verified the signed provider files, warm reuse, FSR and native mode selection, mixed-size rejection and external capture isolation. The [manifest](../dev/test62/build.json) pins the candidate and AMD sampler. These checks did not run the game on the RX 5500 XT.
