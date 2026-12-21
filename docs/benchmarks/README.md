# Patrick benchmark and experiment index

This index is the authoritative map of the numbered hardware experiments. Each test has a report, or an explicit pending record. A build, install, launch, gameplay run, and measured improvement are separate milestones and must never be conflated.

## Hardware under test

- GPU: AMD Radeon RX 5500 XT 8 GB (RDNA1)
- CPU: AMD Ryzen 5 3600
- RAM: 32 GB DDR4
- Driver for the December 17–19 controlled series: AMD `32.0.21045.35002`
- Title profile commonly used: Xbox Series S

## Numbered tests

| Test | Experiment | Outcome / status | Report |
|---:|---|---|---|
| 1 | Automatic stream/card budget baseline | Late-session decline; peak sampled 18.8 FPS, later 8.4 FPS; VRAM over budget | [Test 1](2026-12-17-test-1-automatic-budget.md) |
| 2 | 2,200 MiB stream budget | Did not cap total VRAM; late samples 7.2 FPS | [Test 2](2026-12-17-test-2-stream-budget-2200.md) |
| 3 | 5,600 MiB card-budget policy | Policy moved/reclaimed memory but did not cap use; severe late slowdown | [Test 3](2026-12-18-test-3-present-pacing-pivot.md) |
| 4 | First OS-level PresentMon capture | Completed; ~16.26 FPS average, GPU busy high; not matched A/B | [Test 4](2026-12-18-test-4-presentmon-analysis.md) |
| 5 | PresentMon + runtime telemetry | Completed; ~18.36 FPS mean, late decline and memory pressure; quality settings confounded | [Test 5](2026-12-18-test-5-presentmon-analysis.md) |
| 6 | Early distance-aware streaming pressure; higher-quality baseline | Build/tests/install passed; gameplay baseline, not a durable VRAM fix | [Test 6](2026-12-19-test-6-baseline-for-test-8.md) |
| 7 | Heap sizing / compaction / residency candidate | Build/install passed; user reported no meaningful improvement and substantial visual regression | [Test 7](2026-12-19-test-7-memory-residency.md) |
| 8 | Vodka Legacy 0.8.0 + selected visual fixes | 12.31 FPS, partial capture | [Test 8](2026-12-19-test-8-pending.md) |
| 9 | Screen probes and VRAM | 13.05 / 16.56 FPS | [Test 9](../TEST-9-PERFORMANCE.md) |
| 10 | Adaptive policy / geometry fine | GeometryFine retained | [Test 10](../TEST-10-PERFORMANCE.md) |
| 11 | Packing and reuse | No decisive single-variable gain | [Test 11](../TEST-11-PERFORMANCE.md) |
| 12 | Async and residency | Wide incomplete | [Test 12](../TEST-12-PERFORMANCE.md) |
| 13 | Stream scheduling | Incremental performance | [Test 13](../TEST-13-PERFORMANCE.md) |
| 14 | Memory headroom and mesh work | Relief selected; all over budget | [Test 14](../TEST-14-MEMORY.md) |
| 15 | 720p, ambient and quality isolation | Faster; memory unresolved | [Test 15](../TEST-15-MEMORY.md) |
| 16 | 936p release memory policy | RC1 Release selected; RC2 validation pending | [Test 16](../TEST-16-RC2.md) |

[Pre-release 1.0.1 comprehensive benchmark report](2026-12-20-pre-release-1.0.1.md) includes every recoverable numbered test and profile, measured FPS, available memory statistics, and evidence caveats.

## Supporting investigations

- [Combined Tests 1–2 evidence](2026-12-17-rdna1-controlled-tests-01-02.md)
- [Test 6 implementation plan](2026-12-18-test-6-implementation-plan.md)
- [Test 6 controlled baseline report](2026-12-19-test-6-baseline-for-test-8.md)
- [Test 8 source/patch selection and protocol](../TEST-8-RENDER-MEMORY-PLAN.md)
- [RDNA1 VRAM and lighting investigation](../RDNA1-VRAM-LIGHTING-INVESTIGATION.md)

## Reporting rules

1. Keep one report per numbered test. A plan is not a result report.
2. State the exact branch, commit, runtime build/hash, driver, effective settings and capture artifacts when known.
3. Separate automated tests/build/install from game launch and gameplay validation.
4. Mark unavailable or approximate values explicitly. Never fill gaps with inferred numbers.
5. Compare only equivalent scenes, route, duration, cache state, settings and instrumentation. Call out confounders.
6. Record both performance and image quality. A faster but visibly broken result is a failed candidate.
7. Keep raw user game files, footage, saves, proprietary assets and unredacted logs outside Git; commit only reviewed, sanitized text summaries.
8. At the end of each experiment record a decision: Keep / Revert / Investigate / Pending.
