# Development and testing dashboard

This page is the quick status view for the Patrick-RDNA1 RDNA1 hardware work. The detailed reports linked below remain the source of truth for exact capture metadata, per-minute samples, PresentMon percentiles, caveats and decisions.

## Test machine and common profile

- GPU: AMD Radeon RX 5500 XT 8 GB (RDNA1)
- CPU: AMD Ryzen 5 3600 (6 cores / 12 threads)
- RAM: 32 GB DDR4
- AMD driver for the December 17–19 series: `32.0.21045.35002`
- Game profile: Xbox Series S
- Common visual target: full shadows; FSR; Test 6 texture detail one level below the title's choice; preserve the same route and camera for comparisons.
- All FPS values below are observations from their specific capture method. Session-watch minute averages, PresentMon frame-derived averages and individual video-overlay samples are not interchangeable.

## Current Test 16 RC2 — pre-release 1.0.1

See the [full benchmark history](benchmarks/2026-12-20-pre-release-1.0.1.md) and [release gate](PRE-RELEASE-1.0.1.md). RC1 Release is selected, RC2 hardware results pending. The latest profile matrix follows; the original detailed Tests 1–9 entries remain below.

| Test | Hypothesis / profiles | Observed results in profile order | Decision |
|---|---|---|---|
| 10 | Adaptive, GeometryFine, Control | 16.40 / 16.44 / 15.12 FPS | Retain geometry fine |
| 11 | Balanced, Control, Blocks32, NoPack, NoReuse | 16.46 / 16.77 / 15.96 / 15.55 / 16.27 FPS | No decisive packing-only gain |
| 12 | Async, Combined, repeat, Control, Memory, Speed, Trace, Wide | 15.18 / 14.92 / 15.88 / 16.16 / 15.22 / 16.38 / 15.47 / 18.18 FPS* | Wide incomplete; not a winner |
| 13 | Async, Core, Fine, Speed | 16.09 / 15.70 / 16.21 / 16.55 FPS | Incremental, memory still unresolved |
| 14 | AsyncFine, Async, Relief, Reserve, Ring12, Shared, Tight, Trace | 17.74 / 17.86 / 19.90 / 18.68 / 16.74 / 17.65 / 17.71 / 17.43 FPS | Relief selected at 1664×936; all exceeded budget |
| 15 | Lean, StockLight, NoAmbient, Fit | 23.69 / 22.71 / 22.75 FPS; Fit missing PresentMon | 720p demonstrates potential, ambient-off not a memory fix |
| 16 RC1 | Release, Reserve, Control, Spill | 22.61 / 21.27 / 20.59 / 19.68 FPS; Release GPU-heavy 18.86 | Release best tails; budget gate not met |
| 16 RC2 | Release, Reference; diagnostic Reserve, Spill, Control, Performance, Trace | Hardware validation pending | 1024 MiB bounded admission reserve; prepared for final review |

*Wide incomplete. Whole capture FPS includes opening/menu time.

## Numbered development history

| Version | What was tested | Measured performance / memory | Outcome |
|---|---|---|---|
| Test 1 | Automatic stream and card budgets; full shadows; Series S | Session-watch: 18.8 FPS at best sampled minute, declining to 8.4 FPS late. Dedicated VRAM reached 7,321 MiB against a 6,636 MiB budget. | Baseline showed late-session decline and memory pressure. |
| Test 2 | Explicit 2,200 MiB stream budget; otherwise matched to Test 1 | Best sampled world-minute 17.3 FPS; late sample 7.2 FPS. Final dedicated use 7,420 MiB vs 6,622 MiB budget; shared GPU memory about 1,912 MiB. | Did not cap total VRAM or improve the trend. Return to automatic budget. |
| Test 3 | 5,600 MiB card-budget policy and memory movement/reclamation | Session-watch samples ranged from 7.4 to 21.9 FPS; 7,408 MiB dedicated at minute 8 vs 6,611 MiB budget. Present-related hitch samples reached 133.1 ms total frame interval, with 61.8 ms reported present time. | Policy moved/reclaimed memory but was not a hard cap and did not resolve late slowdown. The report's prose says 17.5 FPS was the best minute, while its table includes 21.9 FPS at minute 1; retain this discrepancy rather than silently choosing one. |
| Test 4 | First OS-level PresentMon capture; automatic budgets | 7,411 game frames over about 7m36s; mean frame time 61.49 ms (16.26 FPS), median 62.08 ms, P95 95.26 ms, P99 117.92 ms. Median GPU busy 61.29 ms. | First OS-level frame-time baseline; not a controlled A/B against Tests 1–3. |
| Test 5 | PresentMon plus runtime memory/residency telemetry | 8,299 frames over about 7m32s; mean 54.47 ms (18.36 FPS), median 52.49 ms (~19.05 FPS), P95 85.38 ms, P99 99.58 ms. Late per-minute averages fell to 11.9 FPS in minute 6. Dedicated use reached 7,161 MiB vs 6,630 MiB budget. | Higher aggregate than Test 4, but not a controlled improvement; runtime automatically used FSR and texture detail two levels below title choice. |
| Test 6 | Early distance-aware streaming-pressure policy; selected higher-quality baseline | Run 2: 7,965 frames/about 8 min; whole-capture ~16.6 FPS, excluding first minute ~15.6 FPS, median rate excluding first minute ~16.8 FPS, P95 99.6 ms, P99 119.0 ms. Peak reported card use ~7,271 MiB. | Build, targeted tests and install passed; gameplay remained memory-pressured. Test 6 is the comparison baseline for Test 8. |
| Test 7 | Upstream PR #971 heap sizing / compaction / trimming candidate | No reliable numeric FPS aggregate preserved in the report. Approx. 7,284 MiB dedicated vs 6,638 MiB budget; approx. 1,894 MiB shared use. | Build/install passed, but user reported no meaningful performance improvement and substantial visual-accuracy regression. Rejected; not used as Test 8 base. |
| Test 8 | Visual baseline | 443 seconds, 12.31 FPS average and 7.28 FPS during seconds 240–420 | Keep visuals, investigate late slowdown |
| Test 9 | Targeted probe shader and VRAM changes | 13.05 / 16.56 FPS | Indexed run promising; pressure persists |

## PresentMon comparison at a glance

| Test | Frames | Mean FPS | Median frame time | P95 frame time | P99 frame time |
|---|---:|---:|---:|---:|---:|
| 4 | 7,411 | 16.26 | 62.08 ms | 95.26 ms | 117.92 ms |
| 5 | 8,299 | 18.36 | 52.49 ms | 85.38 ms | 99.58 ms |
| 6 | 7,965 | ~16.6 | Not preserved in summary | 99.6 ms | 119.0 ms |

These are not strict same-scene A/B comparisons. Test 5 had runtime-applied FSR and a two-level texture-detail reduction; Test 6 changed the memory policy and retained a one-level texture reduction. Compare only with those qualifications in mind.

## Historical Test 9 candidate

The Test 8 RX 5500 XT capture spanned 443 seconds at 12.31 FPS, with 7.28 FPS over seconds 240–420. Test 9 retains its visual changes and targets the late slowdown. See the [performance investigation](TEST-9-PERFORMANCE.md).

## Test 8 baseline

- Active branch: [`patrick-test8`](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/patrick-test8)

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. A partial gameplay benchmark is available above.

[Run and collect the benchmark](../README-TEST8.md)

Test 8 keeps the Test 6 visual settings and excludes the failed Test 7 allocator patch stack, global AMD capability overrides, forced system-memory allocation, shader skips and blanket texture-quality reductions. It tests render correctness, VRAM estimation/policy, AMD ambient fallback policy, and bounded startup pipeline-worker behavior.

## Detailed reports and raw evidence inventory

- [Benchmark index — Tests 1–16](benchmarks/README.md)
- [Tests 1–2 combined controlled report](benchmarks/2026-12-17-rdna1-controlled-tests-01-02.md)
- [Test 3 card-budget and frame-pacing report](benchmarks/2026-12-18-test-3-present-pacing-pivot.md)
- [Test 4 PresentMon report](benchmarks/2026-12-18-test-4-presentmon-analysis.md)
- [Test 5 PresentMon + runtime telemetry report](benchmarks/2026-12-18-test-5-presentmon-analysis.md)
- [Test 6 baseline for Test 8](benchmarks/2026-12-19-test-6-baseline-for-test-8.md)
- [Test 7 negative gameplay result](benchmarks/2026-12-19-test-7-memory-residency.md)
- [Test 8 historical report](benchmarks/2026-12-19-test-8-pending.md)
- [Test 8 render/memory plan and patch selection](TEST-8-RENDER-MEMORY-PLAN.md)
- [Test 8 branch status and promotion gates](TEST-8-BRANCH-STATUS.md)

## Reporting rules

1. Preserve negative results and regressions; do not hide them.
2. Distinguish session-watch FPS, PresentMon-derived FPS, and single video-overlay readings.
3. Record average, median, P95/P99 frame time, per-minute trend, frame count and exact capture duration when a CSV exists.
4. Record dedicated/shared GPU memory against the DXGI budget and the relevant runtime counters.
5. Record actual effective graphics settings, including any runtime-applied FSR or texture reductions.
6. A build, test-suite pass, install, launch, and gameplay improvement are separate milestones.
7. Never invent missing FPS or benchmark values. Keep unavailable metrics explicitly marked as unavailable.
