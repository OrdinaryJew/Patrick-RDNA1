# Pre-release 1.0.1 — numbered hardware evidence, December 17–20, 2026

Status: Test 16 RC2 is the source integration candidate, not a stable release. The currently tested proof is RC1. Hardware: RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB DDR4, AMD driver 32.0.21045.35002 in the controlled series; Series S profile. Actual DXGI budget varies and is below nominal card capacity.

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
| 16 RC2 | Release, Reference; diagnostic Reserve, Spill, Control, Performance, Trace | Hardware validation pending | 1024 MiB bounded admission reserve; prepared for final review |

*Wide was interrupted and cannot be ranked. Tests 1–3 use session-watch samples; Tests 4–16 use whole-capture primary-swap-chain PresentMon averages where available. They are not equivalent to steady gameplay. Older archives sometimes contain cumulative logs across profiles; do not assign whole-log VRAM peaks to an individual run unless the capture clock matches. No raw logs, saves, paths or video are published.

## Interpretation

- Tests 1–3 established that category sizing and admission targets do not hard-cap local VRAM. Test 3 report has inconsistent peak sample values (17.5 prose versus 21.9 in table); preserve this uncertainty.
- Tests 4–6 separated GPU execution workload from present pacing and established the one-level texture baseline. Test 5 had quality confounds. Test 7 rejected despite build success. Test 8 Windows build: 3,384 passed, 0 failed, 79 ignored; visual improvement preserved but late GPU cost rose.
- Test 9 captures: 6,080 frames at 13.05 FPS (p95 139.76 ms), 6,829 at 16.56 (p95 91.64 ms). Tests 10–13 studied smaller geometry chunks, packing, upload scheduling, copy reuse and residency. Results varied and do not justify claiming broad gains from individual changes.
- Test 14 Relief: 19.90 whole capture at 936p; after omitting first 120 s and last 5 s, 18.26 FPS and worst 30 s 13.23 FPS. Minimum interval headroom −493 MiB. All eight profiles went over budget. Trace instrumentation adds overhead.
- Test 15: 720p whole captures were faster, but adjusted (first 120 s and last 5 s omitted) Lean 21.84, StockLight 21.05, NoAmbient 20.71 FPS; worst interval headroom respectively −145, −91, −295 MiB. Fit lacked PresentMon. Disabling ambient did not improve headroom relative to StockLight. The packed history payload change saves only ~1.32 MiB before allocation alignment; do not equate this with total VRAM. 
- Test 16 restored 1664×936, full shadow meshes, original draw/internal scaler and one-level detail. New source changes target safe admission/reclamation, not forced live resource eviction. RC1 results are below.

## Test 16 RC1 — completed opening segments

| Profile | Whole opening FPS | GPU-heavy FPS | Worst 30s FPS | P95 ms | >100ms frames | Minimum headroom MiB | At/over budget ticks | Below 512 MiB ticks |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Release | 22.61 | 18.86 | 14.87 | 68.56 | 33 | −276 | 9.12% | 25.12% |
| Reserve | 21.27 | 18.37 | 13.50 | 73.61 | 42 | −518 | 19.80% | 63.12% |
| Control | 20.59 | 18.25 | 12.17 | 77.01 | 48 | −658 | 28.37% | 63.23% |
| Spill | 19.68 | 17.22 | 11.97 | 84.51 | 100 | −414 | 22.59% | 66.77% |

All four approximately 480 s, exit 0, no reported fatal/device-loss error. Sequence timing differs. GPU-heavy uses 10-second bins where GPU-busy time exceeds 80% of frame intervals, diagnostic only; worst 30s uses rolling presents; headroom uses interval lows against dynamic DXGI budget.

RC2 strengthens bounded predicted reserve (1024 MiB, capped at one-sixth of budget), earlier fence/reference-safe retirement and slower recovery. Reference retains RC1 policy. Shared-upload ceiling remains 768 MiB. Candidate Windows build and source validation passed; actual hardware test still pending. Candidate source 5806dd798f8cc609c9e94d33e8e1f4915ab72b12; ZIP SHA256 a5c5665233fb49a3deed5a77829f92e45afcac100e505082fed4a37586682169; runtime exe SHA256 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7.

## Release conditions

Complete matched eight-minute opening, optional five-minute manual samples (Ctrl+Shift+1 start, Ctrl+Shift+0 cancel), 20–30 minute local-save soak, same visual settings, no fatal or visible regression. Goal: ≥21 gameplay FPS, ≥15 worst rolling 30s, ≥512 MiB minimum headroom and zero at/over-budget ticks. A documented experimental exception requires explicit review; stable publication is not automatic.

See [benchmark index](README.md), [RC2 review](../TEST-16-RC2.md), [release packaging gate](../PRE-RELEASE-1.0.1.md), [Test 16 protocol](../../README-TEST16.md). Earlier individual reports preserve exact historical evidence and provenance.
## RC2 completed hardware opening (final selection)

22.53 opening FPS, 18.01 GPU-heavy, worst rolling 30 s 13.53 FPS, p95 72.21 ms, 45 >100 ms frames, minimum interval headroom −244 MiB, at/over budget ticks 5.83%, below 512 MiB 21.27%. 479.74s, 10,817 frames, 10,680 memory ticks and 476.37s coverage; zero runtime ERROR or panic/device-loss lines. Wrapper recovery supplied the complete telemetry after the initial raw-only archive. User approved shipping RC2 as experimental 1.0.1 despite missing the original performance/headroom gate. Soak and final desktop package gameplay remain unverified. See [release notes](../RELEASE-1.0.1.md).
