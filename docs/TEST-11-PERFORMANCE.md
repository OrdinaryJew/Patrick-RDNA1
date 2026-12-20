# Test 11 memory experiment

## What motivated this build

The measured part of the Test 10 GeometryFine run on the RX 5500 XT contained 103 VRAM snapshots. Local usage met or exceeded the effective budget in 42 of them. The worst sample was 7,072 MiB against 6,406 MiB. The extra reserve stayed at 384 MiB in all 103 samples, even when headroom recovered to 567 MiB. The reserve changes the growth target. It does not allocate a buffer that can be freed.

PresentMon covered 378.9 seconds at 16.44 FPS with a 93.67 ms 95th percentile frame time. Treat this as a partial run. Only 26.05% of frame intervals met the 50 ms goal. A repeatable route with both profiles matters more than comparing different lengths of gameplay.

The leading hypothesis is that retained backing allocations, fragmentation and overlap between old and incoming resources contribute to the peaks. Some of this memory may be required by active content. Median texture heap slack was 91 MiB with a maximum of 179 MiB. The alias layout estimate suggested about 35 MiB more might be saved. These are separate observations at different times. Neither predicts how far the actual peak will fall.

## Changes on top of GeometryFine

* Keep 1 MiB geometry chunks, the existing adaptive category cap, Indexed + Compact, full shadows, lighting fixes and the previous graphics settings. No new mesh generation or lower texture detail setting.
* Track local headroom on 4 to 8 GiB budgets. Subtract a decaying allowance for sudden headroom losses. The reserve rises by at most 32 MiB per sample under normal pressure or 128 MiB when projected over budget. It falls by up to 64 MiB after 30 qualifying ticks of recovery. The cap is the smaller of 384 MiB and one sixteenth of the budget. Invalid samples clear controller state.
* At 192 MiB of reserve or above, shorten idle retention for eligible backed windows and spare card heaps to one second. Keep ownership, reference, age and submission checks. Watch out for repeated uploads when retracing the route.
* Try free slots for small GPU-owned or uploaded copies first, after the applicable direct and alias paths. Use the existing tagged resource lifetime, zeroing and budget gate with 1 MiB new slabs for small requests. Fall back to previous allocation paths on failure.
* Try additional alias packing orders and a bounded-overlap layout. Accept only a smaller plan that passes the runtime overlap checks. Preserve the original layout as fallback.
* Use 16 MiB top texture blocks in Balanced. This can reduce stranded space at the cost of more heap creation or compaction work. Blocks32 isolates this setting.

A simple controller sanity check held each previous headroom observation for 60 ticks, beginning with a 384 MiB reserve. The simulated median reserve was 217 MiB and it reached the maximum in 41 of 103 snapshots. This model omits between-snapshot bursts and feedback from allocations. It measures controller response only. It does not predict VRAM savings.

## How to decide

Use capture rows for the matching log and compare the same regions. Prefer a smaller percentage of samples at budget, a less negative worst headroom and lower local usage without higher non-local usage, queue waits, worse frame times or visual regressions. Percentages are by sample count, so slow scenes can be underrepresented. Compare the second lap with the first. A persistent rise after returning to the start warrants further investigation.

Read vram-probes.csv with vram-summary.csv and frame-summary.csv. A blank field means the matching record was unavailable. P11V1 joins P10G1 and P10V1 by frame within each log every 60 frames.

| Fields | Meaning |
| --- | --- |
| LocalMiB, BudgetMiB, HeadroomMiB | Usage, effective limit and remaining local budget |
| NonLocalMiB, NonLocalBudgetMiB | Latest Windows non-local usage and budget. Rising usage can indicate displacement. |
| ExtraReserveMiB, FastTrim | Controller request and whether the shorter idle timeout is active |
| HeapMiB minus TakenMiB | Texture allocation slack. Live resources may pin these blocks. |
| CardWindowKiB, OwnedKiB, UploadedKiB | Current copy counters. Categories can overlap and must not be summed. |
| RetiredTotalKiB | Cumulative logical window retirements, including windows outside local VRAM |
| FreshTotalKiB, RecycledTotalKiB, MissedTotalKiB | Cumulative small-copy request bytes by new range, reused range requiring clear, or fallback |
| BumpPlaced, BumpHeaps, BumpRefused | Cumulative counts for the original small copy path |
| PackSavedTotalKiB | Sum of planned size reductions across packing calls. This is not a residency measurement. |
| SlabLiveMiB, SlabReservedMiB | Live and kept backing in reusable copy allocation accounting |
| GrowthRejectedMiB, PoolRefusals | Repeated requests can count many times. These are not unique memory savings. |

Use differences between cumulative counters from the same launch. If the new counters appear blank, check capture-validation.txt and the raw log for P11V1. If texture pop-in, flicker, lighting problems or missing geometry appear, record the route position and compare Control. Avoid recording video in the timed comparison.

## Repository review

Screened GitHub search results for related memory changes. The table describes screening depth. Some forks had no readable material, and this is not a full code audit of every fork.

* [Larp-Navi memory work](https://github.com/kazin1898/Larp-Navi/commit/3c17f8c313379f2827651e85e3313047e81282f1) informed the focus on alias placement and small copy heaps.
* [Vodka #4267](https://github.com/skuza-oss/vodka/pull/4267) and [#4260](https://github.com/skuza-oss/vodka/pull/4260) address copy waste. Test 11 uses the pinned runtime's distinct owned and uploaded reuse pools. It avoids changing descriptor offsets or combining resource identities.
* [Vodka #4608](https://github.com/skuza-oss/vodka/pull/4608) and [PERSIA-DZ](https://github.com/persia-dev-dz/PERSIA-DZ) informed pressure-triggered cleanup. Synchronization waits remain intact.
* [Vodka #4170](https://github.com/skuza-oss/vodka/pull/4170) targets committed geometry. This capture uses sparse geometry. [#4261](https://github.com/skuza-oss/vodka/pull/4261) changes hair backing. Both were deferred to preserve the rendering baseline.

| Repository | Material screened |
| --- | --- |
| [skuza-oss/vodka](https://github.com/skuza-oss/vodka) | VRAM commit search results |
| [cgz12345/vodka-legacy](https://github.com/cgz12345/vodka-legacy) | VRAM commit search results |
| [VGLALALA/vodka-rdna](https://github.com/VGLALALA/vodka-rdna) | VRAM commit search results |
| [gabztoo/LumeGX-RDNA1](https://github.com/gabztoo/LumeGX-RDNA1) | VRAM commit search results |
| [conewaffler/larp](https://github.com/conewaffler/larp) | No usable result |
| [LarpCity/larp](https://github.com/LarpCity/larp) | No usable result |
| [Raikzer/vodka](https://github.com/Raikzer/vodka) | README fallback |
| [gleb4456/LARP-no-rtx-fix](https://github.com/gleb4456/LARP-no-rtx-fix) | README fallback |
| [jpfalves/vodka-legacy-lowspec](https://github.com/jpfalves/vodka-legacy-lowspec) | README fallback |
| [sazory28/vodka-nomesh-lowspec](https://github.com/sazory28/vodka-nomesh-lowspec) | VRAM commit search results |
| [susanya27/vodka-gtx1660](https://github.com/susanya27/vodka-gtx1660) | README fallback |
| [Eduardo-p86/vodka-gtx1660](https://github.com/Eduardo-p86/vodka-gtx1660) | VRAM commit search results |
| [donpolloasd/larp-donpollo](https://github.com/donpolloasd/larp-donpollo) | VRAM commit search results |
| [lochuu-1505/vodka-6gb-amer-patch](https://github.com/lochuu-1505/vodka-6gb-amer-patch) | README fallback |
| [JCLDEVER/vodka-radeon](https://github.com/JCLDEVER/vodka-radeon) | README fallback |
| [davigar1391/vodka-rtx4050](https://github.com/davigar1391/vodka-rtx4050) | VRAM commit search results |
| [Vlassh/vodka](https://github.com/Vlassh/vodka) | README fallback |
| [Quarequ/vodka-low-vram](https://github.com/Quarequ/vodka-low-vram) | README fallback |
| [30phzz/VodkaGTA6Altered](https://github.com/30phzz/VodkaGTA6Altered) | README fallback |
| [vedovato90/vodka-orbit](https://github.com/vedovato90/vodka-orbit) | README fallback |
| [psicolog-ia/LVEGAS-vodka](https://github.com/psicolog-ia/LVEGAS-vodka) | README fallback |
| [juvkoo/vodka-4gb-vram](https://github.com/juvkoo/vodka-4gb-vram) | README fallback |
| [Momenzi/Vodka_AMD](https://github.com/Momenzi/Vodka_AMD) | VRAM commit search results |
| [PBT-Research/Coffee-Launcher](https://github.com/PBT-Research/Coffee-Launcher) | No usable result |
| [nastyqc/Vodk-NextGen](https://github.com/nastyqc/Vodk-NextGen) | README fallback |
| [pet3yy/vodka](https://github.com/pet3yy/vodka) | README fallback |
| [andresterrazas/vodka-rtx4060-8gbVRAM-16gbRAM](https://github.com/andresterrazas/vodka-rtx4060-8gbVRAM-16gbRAM) | README fallback |
| [jocost4/vodka-shot](https://github.com/jocost4/vodka-shot) | README fallback |
| [Lebrontosaur/AlchemistVI](https://github.com/Lebrontosaur/AlchemistVI) | README fallback |
| [persia-dev-dz/PERSIA-DZ](https://github.com/persia-dev-dz/PERSIA-DZ) | VRAM commit search results |
| [mfNewport/vodka_8gb](https://github.com/mfNewport/vodka_8gb) | README fallback |
| [izauthentic1-alt/vodka](https://github.com/izauthentic1-alt/vodka) | README fallback |
| [muerteniss/VODKA-0.9.7-MOD-1080Ti-ryzen-55600g](https://github.com/muerteniss/VODKA-0.9.7-MOD-1080Ti-ryzen-55600g) | README fallback |
| [pitxyqq/vodka-slim](https://github.com/pitxyqq/vodka-slim) | README fallback |
| [jati251/cekcokGG](https://github.com/jati251/cekcokGG) | README fallback |
| [isaevlekha-dot/vodka-gtx1660](https://github.com/isaevlekha-dot/vodka-gtx1660) | README fallback |
| [seba192c/vodka_ANR_FG](https://github.com/seba192c/vodka_ANR_FG) | README fallback |
| [l10yd/vodka-6core](https://github.com/l10yd/vodka-6core) | README fallback |
| [e85442695-beep/ignite](https://github.com/e85442695-beep/ignite) | VRAM commit search results |
| [huesss/Kolba](https://github.com/huesss/Kolba) | VRAM commit search results |
| [clemthohere/NEAT-Xbox-compatibility-layer](https://github.com/clemthohere/NEAT-Xbox-compatibility-layer) | VRAM commit search results |
| [xicvz/fayie-world](https://github.com/xicvz/fayie-world) | VRAM commit search results |
| [hunterconatser/tequila](https://github.com/hunterconatser/tequila) | README fallback |
| [KelboLive/VIceBench](https://github.com/KelboLive/VIceBench) | VRAM commit search results |
| [jthmz/Vice-Visor](https://github.com/jthmz/Vice-Visor) | VRAM commit search results |
| [Fabrizio-Franco1405/Vodka-Legacy-RDNA1](https://github.com/Fabrizio-Franco1405/Vodka-Legacy-RDNA1) | README fallback |
| [ihateturtles41sigma/larp-rdna1](https://github.com/ihateturtles41sigma/larp-rdna1) | VRAM commit search results |
| [kazin1898/Larp-Navi](https://github.com/kazin1898/Larp-Navi) | VRAM commit search results |
| [my-git-mirrors/larp-amd-rdna1](https://github.com/my-git-mirrors/larp-amd-rdna1) | VRAM commit search results |
| [Fabrizio-Franco1405/larp-city-rdna1](https://github.com/Fabrizio-Franco1405/larp-city-rdna1) | VRAM commit search results |
| [Ayhamster/larp-rdna1-support-layer-build](https://github.com/Ayhamster/larp-rdna1-support-layer-build) | README fallback |
| [oki2566025/GTA6-Official-RDNA1-RDNA2](https://github.com/oki2566025/GTA6-Official-RDNA1-RDNA2) | README fallback |
| [ahmedahah4/RX5700XT-Larp](https://github.com/ahmedahah4/RX5700XT-Larp) | README fallback |
| [oki2566025/LARP-FALL-v3.5.0-PRECOMPILES-AMD-RDNA1-RDNA2](https://github.com/oki2566025/LARP-FALL-v3.5.0-PRECOMPILES-AMD-RDNA1-RDNA2) | README fallback |
| [dgm21/LumeGX-RDNA1](https://github.com/dgm21/LumeGX-RDNA1) | README fallback |
| [65tiankehan/larp-rdna1-support-layer-build](https://github.com/65tiankehan/larp-rdna1-support-layer-build) | README fallback |
| [Markipler609/LumeGX-RDNA1](https://github.com/Markipler609/LumeGX-RDNA1) | README fallback |
| [devilchao0/LumeGX-RDNA1-3700x](https://github.com/devilchao0/LumeGX-RDNA1-3700x) | README fallback |
| [dafaprasetya/VIllow](https://github.com/dafaprasetya/VIllow) | README fallback |
| [mcd4hell/dibivodka](https://github.com/mcd4hell/dibivodka) | README fallback |
