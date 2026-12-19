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
| Test 8 | Pinned Vodka Legacy 0.8.0 integration plus selected water/fog/sampler/hair visual fixes, AMD policy and worker-count repairs | **No RX 5500 XT gameplay FPS or PresentMon result yet.** The 20 FPS target is a goal, not a result. | Development candidate. Latest repair patch is committed; target Windows tests/build and gameplay validation remain outstanding. |

## PresentMon comparison at a glance

| Test | Frames | Mean FPS | Median frame time | P95 frame time | P99 frame time |
|---|---:|---:|---:|---:|---:|
| 4 | 7,411 | 16.26 | 62.08 ms | 95.26 ms | 117.92 ms |
| 5 | 8,299 | 18.36 | 52.49 ms | 85.38 ms | 99.58 ms |
| 6 | 7,965 | ~16.6 | Not preserved in summary | 99.6 ms | 119.0 ms |

These are not strict same-scene A/B comparisons. Test 5 had runtime-applied FSR and a two-level texture-detail reduction; Test 6 changed the memory policy and retained a one-level texture reduction. Compare only with those qualifications in mind.

## Current Test 8 development status

- Active branch: [`patrick-test8`](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/patrick-test8)
- Latest repair commit: [`892b4de`](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/892b4de4a80df21f4cfdb22d84de8064fd447f01)
- Source pins: Vodka Legacy `5df866d324069c4991508f8d14d1492eebae852e`; upstream Vodka `7fc1ea06e380a0159d895c24743615d24f23bcdc`.
- **Latest recorded Windows test attempt (2026-12-19): 2,067 passed, 3 failed, 64 ignored.** The test command stopped in `larp-gpu --lib`; the release build, shader validation, install and gameplay stages were not reached.
- Remaining failures:
  - `pipeline::make::tests::a_warm_start_fills_the_cpu_when_memory_is_free`: actual worker count 6, expected 8 (assertion context: `8 31 20`).
  - `pipeline::make::tests::warm_start_workers_leave_a_cold_cache_and_the_finished_startup`: boolean assertion returned false, expected true.
  - `vendor::tests::only_vendor_module_selects_host_policy`: scanner still flags `cardmem.rs:1678: use crate::vendor for on_wine`.
- This is an improvement over the preceding 2,063-pass / 7-failure attempt, but Test 8 remains **failed and unvalidated**. The 2,067/3 result predates the latest repair commit; no post-repair Windows test has run yet.
- The revised patch now sizes the initially spawned pool from the fitted hold count with the installed-RAM cap, while keeping explicit worker overrides intact. Warm-start extras have a separate phase-fence retirement path, so they do not get confused with opt-in recovery reserves. Card-copy packing now reads AMD/Wine policy through `vendor.rs`; the scanner exception list is not broadened.
- Next gate: reconstruct from pinned sources and rerun the full targeted suites. Do not proceed to release build, install or gameplay until tests and shader validation pass.

Test 8 keeps the Test 6 visual settings and excludes the failed Test 7 allocator patch stack, global AMD capability overrides, forced system-memory allocation, shader skips and blanket texture-quality reductions. It tests render correctness, VRAM estimation/policy, AMD ambient fallback policy, and bounded startup pipeline-worker behavior.

## Detailed reports and raw evidence inventory

- [Benchmark index — Tests 1–8](benchmarks/README.md)
- [Tests 1–2 combined controlled report](benchmarks/2026-12-17-rdna1-controlled-tests-01-02.md)
- [Test 3 card-budget and frame-pacing report](benchmarks/2026-12-18-test-3-present-pacing-pivot.md)
- [Test 4 PresentMon report](benchmarks/2026-12-18-test-4-presentmon-analysis.md)
- [Test 5 PresentMon + runtime telemetry report](benchmarks/2026-12-18-test-5-presentmon-analysis.md)
- [Test 6 baseline for Test 8](benchmarks/2026-12-19-test-6-baseline-for-test-8.md)
- [Test 7 negative gameplay result](benchmarks/2026-12-19-test-7-memory-residency.md)
- [Test 8 pending result report](benchmarks/2026-12-19-test-8-pending.md)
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
