# RDNA1 VRAM investigation pivot — card-budget pressure experiment

Date: 2026-12-18
Branch: `patrick-lighting-vram-optimization`
Target: AMD Radeon RX 5500 XT 8 GB, Xbox Series S profile

## Decision

Do not continue lowering `StreamBudget`, and do not spend the next run on uncapped descriptors. The two controlled runs show that the streamed-texture budget is not the dominant lever for the observed total VRAM pressure. The next controlled experiment should use the runtime's separate `--card-budget` mechanism to make its memory policy behave as if the usable GPU budget were smaller, while leaving stream budget automatic.

This is a pressure-policy experiment, not a hard VRAM cap and not a patch to the allocator binary.

## Evidence from the two runs

Test 1 used automatic stream budget. Test 2 used 2,200 MiB explicit stream budget. Test 2 manifest verifies:
- `StreamBudgetMiB=2200`
- `CardBudgetMiB=automatic`
- `ShadowMode=0`
- `UncappedViewsDiagnostic=False`
- `RuntimeMarker=vodka-legacy-v0.8.8`
- Runtime executable SHA-256 `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`
- Runtime executable size 31,763,456 bytes
- GPU RX 5500 XT, driver `32.0.21045.35002`
- Process exited with code 0.

Test 2's runtime card-memory samples show:
- At the first sample: card use 2,964 MiB, budget 7,383 MiB.
- Later samples: card use 6,512 MiB against 6,626 MiB, then 6,381 MiB against 6,546 MiB, 6,477 MiB against 6,623 MiB, 7,033 MiB against 6,626 MiB, 7,254 MiB against 6,617 MiB, and 7,351 MiB against 6,626 MiB.
- In the final sample, layer pools included approximately 1,397 MiB alias pool, 1,336 MiB geometry, 1,143 MiB streamed textures, 1,029 MiB texture objects, 728 MiB title copies, 174 MiB fed graphics heap, and 13 MiB bind.
- The final sample had all 900 budget samples over target and 900 at-budget samples. Dedicated card use exceeded the reported budget by about 725 MiB.
- The 2,200 MiB stream target did not keep the total card allocation under budget. Streamed textures were still around 1.1–1.2 GiB while geometry and other pools grew.

The scene-break samples also show retirement-queue counts falling back to zero between transitions, then rising again. This is evidence of bursty resource retirement and scene churn, not proof of a permanent leak. Across a scene break, FPS fell from 17.7 to 13.1 and later from 18.0 to 10.8, while geometry and streamed texture allocations increased. GPU wait remained low in these samples, so CPU-side translation/streaming/driver work may contribute in addition to memory pressure.

## What the source says about card budget

Pinned Vodka Legacy v0.8.8 `larp/crates/larp-gpu/src/cardmem.rs`:
- `--card-budget` replaces the system-reported budget only when the requested value is lower.
- The target is the chosen budget minus a margin (at least 256 MiB).
- When pressure rises, the runtime first drops cache (kept mip textures and free heap space), then moves eligible placeable copies to PC memory.
- Title-demand allocations are not generally refused by this mechanism. The source explicitly warns that stepping down the title's streaming budget can cause repeated refused loads and slow shedding.
- `Pool::Geometry` is classified as title demand, not placeable. Therefore a lower card budget is not expected to directly cap geometry allocations.
- Required pools are never refused.

Relevant source: [Vodka Legacy v0.8.8 cardmem.rs](https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/larp/crates/larp-gpu/src/cardmem.rs).

This distinction matters: `--card-budget` may save VRAM by dropping cached mips and moving eligible copies to system RAM, but it cannot be advertised as a geometry cap or guaranteed hard limit. The next test determines whether those reclaimable/relocatable categories are large enough to improve the actual frame-time collapse.

## Test 3 — 5,600 MiB effective card budget

Keep the stream budget automatic and change only the card budget:

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-RDNA1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -Console series-s -StreamBudget 0 -CardBudget 5600
```

Hold constant:
- Same opening escape sequence and starting point.
- Same resolution, FSR mode, texture quality and all other game settings.
- Same driver and runtime executable.
- Series S console profile and full shadows.
- Do not enable `-UncappedViews`.
- Run for about 10 minutes, including the outdoor transition.

Why 5,600 MiB:
- It is a meaningful reduction from the observed ~6.6 GiB reported budget without pretending the 8 GB card has only 5.6 GB physically.
- The source will target roughly 5.25 GiB after its margin.
- It should cause earlier cache trimming and more title copies to be allocated in PC memory rather than card memory.
- This PC had several GiB of free physical RAM and commit headroom in the supplied run, so a moderate relocation experiment is reasonable. Still watch shared GPU memory and system commit; do not assume host memory is free performance-wise.

Abort if the game becomes unstable, displays severe corruption, or system commit headroom collapses. Roll back by launching the normal Patrick profile with `-CardBudget 0` (or omitting the parameter).

## How to judge Test 3

Compare the same outdoor time window:
1. Dedicated VRAM versus DXGI budget and the runtime's `card_mb` / `budget_mb`.
2. Pool sizes: Geometry, Streamed, Textures, Copies, AliasPool, and cache/mips.
3. Shared GPU memory, PC commit and free commit headroom.
4. FPS, 1% lows if available, hitch intervals, and GPU wait.
5. Texture detail/pop-in, lighting, shadows, reflections, geometry disappearance and device-removal events.

Success is not simply lower dedicated VRAM. The test must also improve or preserve outdoor frame pacing without unacceptable texture/geometry corruption or excessive shared-memory stalls.

## Source-level patch direction — not yet implemented

The logs point toward geometry allocation and scene-transition resource churn as the next source investigation. The geometry pool reaches roughly 1.3 GiB. However, the current source classifies geometry as title demand and uses sparse/reserved resources whose GPU virtual addresses and tile mappings have lifetime constraints. Blindly changing Geometry to Placeable, rejecting geometry allocations, or forcibly unmapping live pieces could corrupt draws or crash the device.

A real allocator patch should first establish:
- Which geometry pieces are live, retired, or reusable at each scene transition.
- Whether sparse tile mappings are released only after the relevant GPU fence completes.
- Whether empty heap blocks are retained after their final tile is returned.
- Whether allocation accounting double-counts mapped tiles, heap slack, or retirement-queue ownership.
- Whether the same geometry backing is being re-created or retained across the outdoor transition.

Only then should a narrowly scoped reclaim/compaction change be made, with unit tests for fence-safe release, reuse, and address stability, plus a native GPU regression run. The current Patrick build embeds a precompiled Vodka Legacy release; changing Patrick's launcher alone cannot patch this allocator. No allocator algorithm fix is claimed by this branch update.

## Descriptor-capacity issue

The title requests more descriptor view slots than the portable host range. This remains a separate correctness/visualization issue. The uncapped-view switch should be tested later as an isolated descriptor diagnostic, not conflated with the VRAM experiment. A descriptor heap-size change is not itself a VRAM allocator fix.

## Files changed in Patrick

- `Run-Patrick-RDNA1-Experimental.ps1`: profile manifest now records `Console`; console target and explicit/automatic card budget are printed accurately.
- This document: updated diagnosis and Test 3 protocol.



## Test 3 outcome — 5,600 MiB card-budget policy

Test 3 was completed on the RX 5500 XT with automatic stream budget, `CardBudgetMiB=5600`, `ShadowMode=0`, and the runtime-reported Xbox Series S title profile. The full analysis is in [Test 3 — card-budget pressure and frame-pacing pivot](2026-12-18-test-3-present-pacing-pivot.md).

The policy actively moved/reclaimed copies (final summary: 14,531 moved copies / 1,899 MiB) but did not hold card use to its 5,600 MiB policy value: the final summary reported 7,376 MiB card use and 1,776 MiB over budget. FPS fell to 7.4 at minute 8. Hitch records repeatedly showed 48.8–80.8 ms in `present_ms` with 0.0 ms `gpu_wait_ms` in representative samples. Therefore, do not continue lowering card budget as the next experiment. Restore automatic card budget and isolate Windows presentation/frame pacing with an OS-level PresentMon trace before changing swapchain or allocator behavior.

This does not prove Present is the root cause. It is the strongest new measurement lead and needs independent OS-level correlation. No runtime binary or renderer algorithm was changed.
