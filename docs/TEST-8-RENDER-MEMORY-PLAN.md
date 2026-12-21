# Patrick Test 8 — render correctness + VRAM investigation

## Branch and baseline

Branch: `patrick-test8`
Comparison baseline: Test 6; `patrick-lighting-fix` remains a separate investigation branch. Test 8 is not based on or merged with the lighting branch.
Test 6 remains the comparison baseline. Test 7 is retained as a negative result and is not used as the new baseline.

Hardware: AMD Radeon RX 5500 XT 8 GB (RDNA1), Ryzen 5 3600 (6C/12T), 32 GiB RAM, Windows 11, AMD driver 32.0.21045.35002.

## Test 6 baseline

- Test 6 used the v0.8.8 Legacy candidate, upstream Vodka 0.7.6, Series S, FSR, full shadows, and `texture_detail = 1 level down`.
- Test 6 footage (2026-12-18 16:10:25): the sampled indoor overlay showed about 15 FPS / 65.6 ms, GPU 100%, dedicated VRAM 6.5 GB against a 6.6 GB target / 6.8 GB DXGI budget, and shared GPU memory about 1.7 GB. A later outdoor sample showed about 11 FPS / 90.2 ms and dedicated VRAM around 7.0 GB. These are individual video-overlay samples, not session averages.
- Test 6 runtime logs and PresentMon results are documented in `docs/benchmarks/2026-12-19-test-6-baseline-for-test-8.md`.
- Test 6 PresentMon coverage was incomplete; don't claim a strict same-route FPS delta unless both captures cover equivalent segments.

## Test 7 negative result

Test 7 added upstream PR #971 to the Test 6 stream policy, but did not improve the memory/performance outcome. Its uploaded results showed approximately 7,284 MiB dedicated use against a 6,638 MiB budget, 1,894 MiB shared use, and late-session slowdown. User reported a clear visual-accuracy regression. Do not use Test 7 as baseline or silently carry its patch stack forward.

## Test 8 candidate source

Use the newer **Vodka Legacy `vodka-dev`** integration candidate, pinned at Legacy commit `5df866d324069c4991508f8d14d1492eebae852e`, which integrates upstream Vodka 0.8.0 commit `7fc1ea06e380a0159d895c24743615d24f23bcdc`. The Legacy preparation recipe pins the upstream tree `f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41` and checks the complete overlay/post-patch tree before build.

Meaningful changes already included by this candidate:
- Upstream #3969 AMD plain-branch shader rewrite across AMD shaders, specifically reported to fix black terrain and stretched mud/ground geometry on RDNA. This is the most direct render-correctness candidate for RDNA1.
- AMD ray-query committed-triangle hit guards, intended to prevent out-of-bounds ray-query behavior/device loss.
- Upstream #3693 GPU residency and allocator diagnostics: per-pool D3D12MA block/allocation bytes, per-pool free space, residency CPU wait/gate timing, pending paging counts and residency hitch attribution.
- Upstream 0.8.0's larger CPU/VRAM pass: submission/descriptor/streaming/mip and allocation improvements, VRAM-aware copy-slab retirement, 2 MiB RT slabs, lazy depth-plane twins, small-buffer packing and faster VRAM-pressure recovery.
- Legacy follow-ups: submission-retirement diagnostics, alias-pool provenance/accounting, committed-vs-placed alias-barrier correctness, and shader manifest/cache safeguards.

This is a development candidate, not a stable release. Its published Windows/WARP checks are not RX 5500 XT gameplay validation. The current Test 8 builder also applies `tools/patches/test8-repair.patch`: known-architecture-first VRAM pool estimation, centralized AMD vendor policy for the ambient fallback, and a RAM-capped startup pipeline-worker hold. These changes directly address the eight previously failing tests, but the full Cargo suite still has to pass after patch application.

The upstream 0.8.0 source also already includes the AMD wave32 lane-number correction from VODKA-RDNA #141 / upstream #2573 (window-glass horizontal bands on 64-lane AMD hosts), and the upstream #3802 full record-pool guard, #4224 oversized indirect-dispatch splitting, and #4160 comparison-sampler mip-bias correction. These were verified in the 0.8.0 source/changelog and are not redundantly backported.


## Selective visual-correctness backport

Test 8 also applies the AMD-relevant visual fixes from [VODKA-RDNA PR #348](https://github.com/VGLALALA/vodka-rdna/pull/348), derived from larp-more-better v0.6.3 (GPL-3.0-or-later). The exact selected patch is stored at `tools/patches/test8-visual-quality.patch` and the builder requires `git apply --check` to succeed before applying it.

Included:
- Correct comparison-sampler reduction bits (minimum reduction is replaced with comparison, rather than accidentally becoming maximum reduction), affecting shadow sampling.
- Correct full-resolution water temporal resolve coordinates/stores to address reflection ghosting/races.
- Bounds-check fog ray-coordinate tile lists to keep padding tiles out of compacted work.
- Guarded hair tile-shadow title patch with exact byte matching; it safely declines if the game executable does not match the expected bytes.

Intentionally excluded from PR #348:
- The texture-bias easing change in `crates/larp-gpu/src/sampler.rs`; it could soften apparent texture detail. Test 8 leaves the existing Test 6 sampler bias untouched so texture sharpness remains comparable.
- `settings/held.rs` and settings hooks that clamp sun directional shadows to Low, GI Ultra to High, tree/imposter quality, alpha transmission and local shadows. These can lower the requested graphics settings and conflict with the user's visual-quality requirement.
- No global shader capability override or unsafe driver setting is added.

PR #348's own report says its tests/type checks passed but **it had not been tested in-game**. The backport is therefore a hypothesis for Test 8, not a proven fix. The build runs tests for `larp`, `larp-game`, `larp-gpu`, `larp-shader` and `larp-hle`, not only the GPU crate. The RDNA1 runner additionally enables `LARP_PS_KEEP_WATERFALL=1`; the pinned translator supports this switch and includes its effective value in shader and pipeline cache fingerprints. It preserves bounded pixel-shader resource-index behavior on this non-barycentric RDNA1 path, and is a translation-stability workaround rather than a graphics-quality reduction.


## Additional RDNA memory-fork findings

Reviewed VODKA-RDNA's recent merged work:
- [#233 memory savings from the jaxe fork](https://github.com/VGLALALA/vodka-rdna/pull/233): small-copy packing (the report cites 1.4 GB of committed VRAM for 361 MB of copies in an RMV trace), residency-priority tiers, BCpack decode working-set reduction, and opt-in tiered mip trimming. This is a high-value follow-up for an 8 GB AMD card, but it changes many allocator/host paths and was built against a different source generation; it is not blindly stacked onto the 0.8.0 candidate.
- [#213 paging watchdog](https://github.com/VGLALALA/vodka-rdna/pull/213): bounded 50 ms residency waits, paging-stall accounting, and VRAM shedding outside locks when the card is at/past target. Highly relevant to 8–10 GB cards; defer until the new 0.8.0 residency code is compared to the patch, to avoid duplicating or conflicting wait logic.
- [#214 earlier heap compaction](https://github.com/VGLALALA/vodka-rdna/pull/214): scans from 192 MiB slack for the normal 128 MiB block and backs off eight frames after no progress. Its report is an eligibility calculation, not proof that moves/FPS improve.
- [#260 idle list-buffer trimming](https://github.com/VGLALALA/vodka-rdna/pull/260): reclaims cold GPU_UPLOAD scratch and DEFAULT constant slabs during card-pressure sweeps; bounded to 16 releases per pool per sweep.
- [#300–#302 mip reuse/burst series](https://github.com/VGLALALA/vodka-rdna/pull/302): recent-key retention, spare-memory mip preparation, and coarser-mip borrowing. These are opt-in and need a visual comparison; don't turn them on in the first run.
- [#325 sparse residency check opt-in](https://github.com/VGLALALA/vodka-rdna/pull/325): prevents a diagnostic full reserved-chunk walk on every submission from taxing frame time by default.

These are documented as follow-up candidates; no code from these PRs is currently included in Test 8.

## Patch selection and exclusions

Do not blindly stack open PRs on top of the newer 0.8.0 source. In particular:
- #971 and #547 are open, source-overlapping 8 GB allocator changes. #971 was already tested in Test 7 without a meaningful result. Re-evaluate against the new source before backporting.
- #547's 64 MiB retained-mip ceiling and tighter texture reserve may increase mip eviction/blur. Do not include these quality-affecting changes in the first Test 8 candidate.
- #975 deliberately escalates pressure to levels 3–4 when hard budget is exceeded, thinning nearest texture bands, and adds shadow demotion. Exclude from first Test 8 to protect near-field texture detail and visual fidelity.
- #2457's dedicated 4 MiB geometry heap is a promising fragmentation fix but is a separate, not-yet-integrated change. Keep it as a follow-up experiment after Test 8 telemetry identifies geometry heaps as a real source of pinned slack.
- #1675 overlaps multiple allocator/host files and is not needed on top of 0.8.0's broader CPU/VRAM pass. Do not layer it in without a fresh diff and conflict/test review.


## LumeGX alternative reviewed — deliberately not merged

The separate [LumeGX-RDNA1 1.0.8 project](https://github.com/gabztoo/LumeGX-RDNA1/tree/d9b9e5e787613f529fd77745aad0505a9972d2c5) was reviewed as an alternative reference. It explicitly targets RDNA1 and documents RX 5700 XT testing. Its former experimental Patrick branch has been removed; its upstream repository remains available as research material. Its reported work includes a screen-depth probe lighting path for non-ray-tracing GPUs, deferred/cloth/shadow shader replacements, shadow-cascade translation, packed uploaded copies, depth-twin copy avoidance, and RDNA1 mesh-record batching.

It is not folded into this Vodka Legacy candidate for these reasons:

- It is a different runtime/source lineage, not a patch series designed to apply to the Vodka 0.8.0 tree.
- Its builder creates a separate `Patrick.exe`-style package and depends on the existing Test 7 runtime to source D3D12/FSR files and title data; it has a different package and launcher model from the current Vodka Legacy workflow.
- Its run profile uses a 2,500 MiB stream budget and a fresh cache, unlike Test 6's automatic memory budgets and preserved cache. That makes direct FPS/VRAM comparisons more confounded.
- Its RX 5700 XT results do not establish behavior on the RX 5500 XT. Combining its screen-probe/shader/allocator changes with the Vodka 0.8.0 candidate would make regressions difficult to attribute and would require a separate port and validation effort.

Decision: keep LumeGX as a documented upstream reference, but make this Vodka Legacy 0.8.0 branch the only active Test 8 build-and-test path. If the Vodka candidate fails visually, LumeGX can be evaluated separately as a controlled alternative rather than merged into the same binary.

## Test 8 protocol

- Keep Test 6 settings unchanged: Series S, FSR, same output/render resolution, full shadows, same save/location, same texture detail (one level down), same route.
- Keep the existing shader cache; upstream 0.8.0 preserves compatible translations and refreshes changed AMD shader keys. `LARP_PS_KEEP_WATERFALL=1` is hashed into shader/pipeline cache fingerprints, so the new translation mode cannot silently reuse the old mode's cache entries. Record first-run translation/pipeline work separately, then perform a same-build warm restart before comparing steady-state performance. Do not delete the Test 6 cache.
- 10-minute PresentMon capture: 2 minutes stationary/low traversal, then 8 minutes repeatable traversal.
- Do not change settings mid-capture. Do not enable optional quality-reducing controls, shader skips, global capability overrides, or unsafe driver overrides.
- Capture video for visual A/B at matching location/camera/lighting, including terrain/shoreline, water/reflections, indoor bright windows, night lights/shadows, vehicle details and texture close-ups.

## Required telemetry

Capture every available signal without changing rendering policy:
- PresentMon per-frame timings and process metrics.
- DXGI local usage/budget, shared/non-local use, budget changes and pressure transitions.
- D3D12MA pool block/allocation bytes and free space per pool.
- Texture streaming pressure level, requested/kept/dropped mips, texture counts/bytes and refusal counts.
- Residency enqueue/pending/peak/wait/gate timing and residency-attributed hitches.
- Heap count/bytes, allocation/release counts, sparse/dense/compaction attempts, moved bytes, refusals and cooldowns where exposed.
- Geometry, RT/DS, alias pool, unpooled/title copies, upload/readback and mip-read pool bytes where exposed.
- Host physical RAM, commit headroom, process working set/private bytes, page faults and CPU thread/submit timing where exposed.
- Shader replacement inventory/fingerprint, cache state, runtime SHA, exact source ledger, settings hash, driver, OS and all environment overrides.
- Keep raw logs and video. Do not add overlapping telemetry categories together as if disjoint.

## Acceptance gates

1. Exact source/overlay tree and shader pack verification.
2. Rust test suites for `larp`, `larp-game`, `larp-gpu`, `larp-shader` and `larp-hle` pass, including the new VRAM architecture-policy tests, AMD vendor-policy checks, worker-cap tests, sampler, water/fog and hair-patch tests; release build passes.
3. Runtime install is backed up and rollback-safe; builder never launches the game.
4. Test 8 must not regress visual correctness versus Test 6. A VRAM improvement that causes obvious texture/lighting loss is a failure.
5. Report memory, performance, visual quality and uncertainty separately. No improvement claim from compilation alone.
