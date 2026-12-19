# Test 8 — Vodka Legacy 0.8.0 render-correctness candidate

**Canonical branch:** `patrick-test8`  
**Baseline:** Test 6, not Test 7  
**Target:** Radeon RX 5500 XT 8 GB (RDNA1), Ryzen 5 3600, 32 GB RAM  
**Status:** Build pending / gameplay not yet evaluated

## Purpose

Test 8 is a controlled candidate intended to address the two unresolved priorities together: rendering correctness and memory/performance diagnostics. It preserves the Test 6 comparison profile rather than lowering requested visual quality to chase an FPS number.

## Candidate source and included work

The builder reconstructs pinned Vodka Legacy development source at commit `5df866d324069c4991508f8d14d1492eebae852e`, integrating upstream Vodka 0.8.0 commit `7fc1ea06e380a0159d895c24743615d24f23bcdc` and the pinned upstream source tree `f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41`.

The candidate includes the selected AMD shader/rendering and ray-query safety work described in [the Test 8 technical plan](../TEST-8-RENDER-MEMORY-PLAN.md), plus a selective visual-correctness patch. The patch excludes changes that would lower shadow/GI quality or soften texture detail. It does not include the Test 7 PR #971 allocator patch stack, the separate LumeGX runtime, global AMD capability overrides, or forced system-memory allocation.

## Fixed comparison profile

- Xbox Series S title profile.
- Full shadows (`ShadowMode=0`).
- FSR and output/render resolution held to the Test 6 settings.
- Texture detail one level below the title's choice, matching Test 6.
- Same save/location, route, camera and scene timing as closely as practical.
- Preserve the existing shader cache; distinguish first-run shader/pipeline work from warm steady-state measurements.
- Primary 10-minute PresentMon capture; no optional GPU timestamp instrumentation in the primary run.

## Build and gameplay status

The builder must complete source integrity checks, targeted Rust test suites, release build, shader-pack verification and backup/install steps before the runtime is considered build-validated. The build does not launch the game.

At the time this report was prepared, the user was waiting for the Test 8 build. No build success, gameplay launch, FPS result, VRAM improvement or visual fix is claimed.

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
