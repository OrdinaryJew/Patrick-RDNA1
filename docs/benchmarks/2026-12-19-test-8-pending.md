# Test 8 — Vodka Legacy 0.8.0 render-correctness candidate

**Canonical branch:** `patrick-test8`  
**Baseline:** Test 6, not Test 7  
**Target:** Radeon RX 5500 XT 8 GB (RDNA1)  
**Status:** source changes prepared; target build and gameplay validation pending

## Purpose

Test 8 is a controlled candidate intended to address rendering correctness and memory/performance diagnostics together. It preserves the Test 6 comparison profile rather than lowering requested visual quality to chase an FPS number.

## Candidate source and included work

The builder reconstructs pinned Vodka Legacy development source at commit `5df866d324069c4991508f8d14d1492eebae852e`, integrating upstream Vodka 0.8.0 commit `7fc1ea06e380a0159d895c24743615d24f23bcdc` and upstream source tree `f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41`.

The Test 8 build applies:
- the selected visual-correctness patch for water temporal resolve, fog ray/tile bounds, sampler comparison decoding, and hair tile shadows;
- the Test 8 repair patch: architecture-first VRAM pool estimation, centralized AMD vendor-policy checks in the ambient fallback and card-memory copy policy, and fitted warm-start worker sizing with separate phase-fence retirement;
- the RDNA1 pixel-shader waterfall-preservation switch in the run profile.

The candidate deliberately excludes the Test 7 allocator patch stack, global AMD capability overrides, forced system-memory allocation, shader skips, and blanket texture-quality reductions. The separate LumeGX runtime is not merged because it is a different runtime lineage with distinct build/cache assumptions.

## Fixed comparison profile

- Xbox Series S title profile.
- Full shadows (`ShadowMode=0`).
- FSR and output/render resolution held to Test 6 settings.
- Texture detail one level below the title's choice, matching Test 6.
- Same save/location, route, camera and scene timing as closely as practical.
- Primary 10-minute PresentMon capture with GPU timestamp timing disabled.
- Cold-cache startup is recorded separately from warm-cache steady-state performance.

## Build and gameplay status

The build script must complete source integrity checks, targeted Rust test suites, release build, shader-pack verification and backup/install steps before the runtime is considered build-validated. The build does not launch the game.

The repair patch was previously checked for clean application against the reconstructed candidate source. That is not equivalent to a successful full Rust test run. The target Windows build and RX 5500 XT gameplay run are still required.


## Automated-test history and current repair status

The Test 8 candidate has had multiple source-test attempts. Keep these attempts separate because they were run against different intermediate patch states:

| Attempt | Result | Interpretation |
|---|---|---|
| Earlier candidate run | 2,068 / 2,070 tests passed | Two failures remained; this was an intermediate source state. |
| Later candidate run | 2,063 passed, 7 failed, 64 ignored | Six worker-count/startup tests and one AMD vendor-policy scanner test failed. |
| Follow-up inspection | Two outstanding failures isolated in an intermediate output | The 16 GB startup hold-worker expectation returned 4 where the test expected 6; the vendor scanner matched the AMD-labelled ambient diagnostic string. |
| Latest Windows attempt (2026-12-19) | **2,067 passed, 3 failed, 64 ignored** | Worker warm-start returned 6 instead of 8; cold-cache/startup boolean assertion returned false instead of true; vendor-policy scanner flagged `cardmem.rs:1678: use crate::vendor for on_wine`. | Improved test count, but still failed in `larp-gpu --lib`; no release build, install or gameplay validation. |

The first repair was committed as [`892b4de`](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/892b4de4a80df21f4cfdb22d84de8064fd447f01). The latest Windows run against that patch state failed with 2,067 passed, 3 failed, 64 ignored. Diagnosis of the exact source and test invariants led to a revised patch committed as [`1158bbb`](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/1158bbb88653a31e3ec3d418c02d2a3580656b05): it separates temporary warm-start worker retirement from recovery-reserve retirement, sizes the initial pool against the fitted hold count and RAM cap, and moves card-copy AMD/Wine selection into `vendor.rs` using the already-selected host policy.

**The revised patch has not yet been run on the Windows candidate.** The 2,067/3 result is the pre-revision result, not a result for commit `1158bbb`. The next required step is a clean reconstruction from pinned sources and the full targeted Rust test suites. Preserve all assertions; do not skip tests or weaken expected values. Release build, shader validation, install and RX 5500 XT gameplay remain unvalidated.

## Required result record

When the user supplies the build output and gameplay archive, append:
- Exact branch commit and builder result.
- Source pin and runtime executable SHA-256/size.
- Rust test names and pass/fail counts.
- Driver, game build, profile manifest and effective settings.
- PresentMon frame count, capture duration, average/median/P95/P99 frame time and per-minute trend.
- Dedicated/shared GPU memory versus DXGI budget and runtime pool/residency counters.
- Same-scene visual comparison: terrain, water/reflections, indoor light, night shadows, hair/tile shadows, texture detail and geometry.
- Regressions, caveats, and a Keep / Revert / Investigate decision.

**Decision gate:** Test 8 is not a success unless the image remains accurate and stable and the performance/memory data improves or provides a clearly justified next lead. Lower VRAM alone, a successful compile, or one brief FPS peak is insufficient.
