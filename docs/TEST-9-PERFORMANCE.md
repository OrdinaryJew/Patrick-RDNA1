# Test 9 performance investigation

## Decision and baseline

Keep the Test 8 image as the comparison point. The standard run changes the screen-probe optimizer and memory policy together. A faster run would support keeping this combination, but would not by itself prove which change helped.

The verified Test 8 runtime came from [c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140). Test 9 branches from [6e9991e5](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/6e9991e589121cbdf1951fca1325a77d375017eb) and applies the same two patches to the same pinned upstream and Legacy inputs before the [performance patch](../tools/patches/test9-performance.txt).

The prior RX 5500 XT capture covered about 443 seconds and 5,456 presents. Average rate was 12.31 FPS. Only 19.28% of frame intervals met 50 ms. Between capture seconds 240 and 420 the rate was 7.28 FPS and no interval met 50 ms. The 600-second test remains outstanding. The prior visual improvement is worth preserving.

| Observed Test 8 measure | Earlier scene | Later route |
| --- | ---: | ---: |
| Median sampled graphics queue time | 50.63 ms | 135.14 ms |
| Screen-probe activation | 6.81 ms | 48.66 ms |
| Emulated mesh raster | 4.68 ms | 17.76 ms |
| Emulated mesh compute | 2.11 ms | 13.09 ms |

These are medians of periodic timing summaries, not additive frame breakdowns. A late memory sample reached 7,170 MiB against 6,349 MiB of local budget. Over-budget memory and expensive GPU work coincided. Causality is unresolved. Even removing 48.66 ms from a 135 ms frame would still leave much more than 50 ms.

## Changes and provenance

1. **Screen-probe activation.** [Vodka issue 3576](https://github.com/skuza-oss/vodka/issues/3576) describes a similar slowdown on an RX 6600. Test 9 adapts the lighting portion of [Raikzer's PR 3964](https://github.com/skuza-oss/vodka/pull/3964) at [779b706b](https://github.com/Raikzer/vodka/commit/779b706bd63e99653c071b6f118f47f24ac78070), derived from [conewaffler's code motion work](https://github.com/conewaffler/larp/commit/0c35161fad8756bc0384b27d15c155ea23515e6f). Legacy already uses an unpromoted binding variant on this hardware. The new pass leaves that selection intact. The translator shares eligible arithmetic across branches for compute hash `39f0e9aeb156a61c` only. It preserves guarded conversions, memory operations and cross-lane constraints, includes the new source in the translator fingerprint, and tags the targeted cache rule. Synthetic tests cover store equivalence, disabled passes and cross-lane use. This is an experimental backport from an open proposal. The stronger RX 6600 report used a broader related pass, [PR 3586](https://github.com/skuza-oss/vodka/pull/3586). The passes overlap. We did not stack them or import the unrelated FSR frame-generation changes.
2. **Mesh scratch.** Reuse Legacy's existing 16-slot allocation option on the targeted 7–8 GiB emulated-mesh path. Retain per-draw group limits and the existing busy-slot flush. For Test 8's standard 8 MiB outputs and 64 KiB compact buffers, the estimated pool falls from 262 to 131 MiB. More frequent flushes could offset savings. Indexed mode can require additional scratch and is optional.
3. **Streaming.** For emulated mesh on 7–8 GiB adapters with a known process budget, bound the automatic category target by one quarter of reported dedicated capacity, rounded down to 64 KiB. With Test 8 inputs this gives about 2,038 MiB instead of 2,461 MiB. This is a target for category sizing, not a predicted VRAM saving. Keep smaller existing targets, manual stream requests, protected small categories and the native admission pool intact. The run profile requests a 9% pressure margin instead of 5%. Inspect distant textures for delayed loads.
4. **Shadow buffers.** [Legacy PR 169](https://github.com/cgz12345/vodka-legacy/pull/169) identified the 8 GiB threshold problem on another Radeon. The Test 8 log independently showed the pool off at 8,151 MiB. The launcher enables the existing small shadow buffer pool and copy slab budget gate for this test process, then restores prior environment values. These are allocation settings, not a shadow quality reduction.
5. **Separate comparison.** Optional ordered indexed unpack uses the existing [Legacy mesh implementation](https://github.com/cgz12345/vodka-legacy/blob/5df866d324069c4991508f8d14d1492eebae852e/docs/v071-dual-maintenance.md) in a new staged folder. Avoid combining fused indexing or forced fast vertex recomputation with the first benchmark.

## Repository review and exclusions

The search covered available public source, issue and pull request results for Vodka, Legacy, NoMesh, LARP and RDNA1 forks. Results are limited by repository availability and indexing. The following links identify the main comparisons.

- [VODKA-RDNA memory work](https://github.com/VGLALALA/vodka-rdna/pull/233), [watchdog](https://github.com/VGLALALA/vodka-rdna/pull/213) and [heap compaction](https://github.com/VGLALALA/vodka-rdna/pull/214). The pinned runtime already uses packed copies and tiered residency priorities. The capture did not isolate a CPU paging stall that would justify changing fence waits or allocator lifetimes.
- [LumeGX-RDNA1](https://github.com/gabztoo/LumeGX-RDNA1/pull/45) and its [shader notes](https://github.com/gabztoo/LumeGX-RDNA1/blob/99732c053d0c77e6cbf28aa3eec155f3c5df7f81/docs/oldwolf-v0.3.3-review.md) informed shader identification and the indexed mesh comparison. Its runtime and shader replacements were not imported.
- [Legacy issue 150](https://github.com/cgz12345/vodka-legacy/issues/150) describes longer-session degradation on RDNA1. Track late frame times and budget readings separately. [Radeon fork](https://github.com/JCLDEVER/vodka-radeon) tiled alias defaults target newer GPUs. [Legacy low-spec](https://github.com/jpfalves/vodka-legacy-lowspec) targets Pascal. [NoMesh low-spec](https://github.com/Gediimas/vodka-nomesh-lowspec) describes more aggressive limits. Avoid broad changes to pipelines, native pools, and visual fidelity in this comparison.
- No Test 7 allocator stack, shader skipping, forced host memory, blanket quality reduction, or changes to the game files. The warm-up, benchmark and collection workflow is documented in [README-TEST9.md](../README-TEST9.md).

## Evaluation

Use the same route, resolution, FSR and driver. Compare rates on the outdoor segment, 95th/99th-percentile frame times, the share within 50 ms, and time trends in GPU samples. Confirm at least 600 seconds of intended gameplay, review image quality, and repeat before claiming sustained 20 FPS. A missing timing entry does not mean zero cost. If geometry or lighting regresses, retain Test 8 and return the Test 9 logs for comparison.
