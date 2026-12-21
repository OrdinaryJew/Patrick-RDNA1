# Patrick Test 10 performance notebook

## Hypothesis

The Test 9 Indexed + Compact run on the RX 5500 XT showed two pools growing together. Comparing the sample just before the large rise with a later sample gives the following values in MiB.

| Memory | Before | Later | Difference |
| --- | ---: | ---: | ---: |
| Local use | 6270 | 6989 | +719 |
| Effective budget | 6454 | 6455 | +1 |
| Streamed textures | 818 | 1302 | +484 |
| Geometry | 756 | 1146 | +390 |
| Copies | 688 | 716 | +28 |
| Alias pool | 1397 | 1397 | 0 |
| Texture objects | 986 | 997 | +11 |
| Unused geometry heap space | 134 | 6 | -128 |

These are snapshots from separate accounting systems. Changes need not sum to the change in DXGI use. In the late sample 854 of 900 frames were at or above the effective budget, with streaming pressure already at level four, only 2 MiB of kept mips, and no RT slabs. The following 900-sample window reached 873 at budget and a worst shortfall of 764 MiB. A cold cache trim alone is unlikely to recover that much. The 16.56 FPS aggregate includes earlier scenes. Late runtime samples fell to roughly 10–12 FPS.

Our working explanation is that the incoming geometry and texture working sets overlap before earlier allocations have drained. A second possibility is that partially occupied chunks keep many tiles resident. A third is a genuinely large live working set. A leak would require a rising floor across repeated visits with the same scene and a chance to retire resources. A single high peak cannot establish that.

## Runtime design

The [Test 9 parent](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/270d65fe1c91bf73c5ceb8b44b4b24fff236ac69) and its three patches stay pinned. [Test 10](../tools/patches/test10-scene.txt) adds a fourth patch on top. See [Test 9 provenance](TEST-9-PERFORMANCE.md).

- On the targeted 7–8 GiB emulated mesh path with an automatic budget, start at the smaller of the existing category target and a quarter of process budget bounded to 1536–1792 MiB. Keep the 64 KiB alignment, small categories and native total admission pool. The original total pool also admits loads needed to finish opening a map or phone.
- Adaptive planning watches actual usage against the effective local budget. After eight consecutive observations at 90% or higher, reserve 192 MiB extra, increasing to 384 MiB at 97% or higher. Cap this addition at 1/16 of the budget. Release one step per 120 consecutive observations below 85%. Missing or out-of-range budgets clear the extra reserve. The reserve affects planning, growth and pressure decisions. Windows still reports its own budget.
- During the reserve period, increase the streaming margin from 9 to 12 percent. Restrict new discretionary local copies by up to another 192 MiB when no manual placement override exists. Existing slab reuse, unmap eviction and alias sharing remain on. An earlier target also affects heap growth and the existing host sweep. Retain the normal over-budget timing. Shorten the cold empty heap wait at target from 5 to 2 seconds, and shorten idle copy slab retention above target. Cap automatic inactive mips at 64 MiB during the reserve period. Keep explicit mip overrides, fence retirement and live references intact.
- Initialize the shared compact preparation pipeline for either indexed or compact mode. Require it before choosing either path. Keep the original draw path if the pipeline cannot be created. The initialization line reports prep_ready, indexed_ready and compact. Preserve 16 ring slots, draw capacity, original lighting, hair, shadows, series-s, FSR settings and the Test 9 shader pack. Leave forced fast vertex recomputation, fused indices and narrower synchronization off.
- Control disables the new memory policy while keeping instrumentation and the mesh fix. MeshDelta adds the existing exact-match root binding optimization to Adaptive. GeometryFine changes only the requested geometry chunk size from 2 MiB to 1 MiB relative to Adaptive. On a tight adapter each heap holds four chunks, giving 4 MiB heaps instead of 8. Smaller chunks can increase tile updates. MeshDelta may trade fewer root writes for more CPU comparisons. Neither experiment is the default.

## Evaluating the probes

Use [the run instructions](../README-TEST10.md). Compare matched outdoor routes with OBS closed. Warm the game, hold still for a minute, drive the same loop twice, then hold still again. Keep the same resolution, save, camera and graphics options. A separate control run with the same route has more value than comparing against a different scene from an older recording.

| File | How to use it |
| --- | --- |
| active-profile.txt and profile logs | Confirm the tuning, mesh path, UTC time, executable and settings hash. Check the actual pipeline availability line in the runtime log. |
| capture-validation.txt | Identify missing/short captures, the primary swap chain and malformed probes. |
| frame-summary.csv | Compare FPS, P95/P99 frame intervals, frames over 100 ms and the fraction within the 50 ms target by minute. |
| gpu-samples.csv | Read graphics, screen probe, mesh compute, raster and compaction costs. Budget summaries cover longer windows. GPU timings can overlap. |
| vram-summary.csv | Look for scope capture and compare the worst sampled headroom, pool sizes then and share of probes at budget. Whole log rows include warmup or other runs. |
| vram-probes.csv | Review each log independently. CaptureSecond is approximate from the PresentMon invocation clock. Samples are every 60 runtime frames when the pager and usable figures are available. This is frame sampling, not a time-weighted measure. |

The P10V1 line uses existing CPU counters and pool accounting after dropping the pressure lock. P10G1 reads sparse occupancy via a nonblocking lock. Busy or unavailable occupancy measurements stay blank. OccupiedKiB includes units pending GPU retirement. CoveredKiB counts all chunks touched by those units. ChunkSlackKiB measures the difference. SparseHeldKiB includes idle chunks awaiting unmap. These values describe sparse buffers only. GeometryFreeMiB describes free space at the heap level. The two slack measures are different and should not be added to DXGI usage. A zero named pool in the CSV means absent or under one MiB. Missing heap readings remain blank.

GrowthRejectedMiB and CopyRejectedMiB count requested bytes declined by the respective checks since launch. Retries may repeat bytes. They are neither bytes saved nor unique assets. CompactNoRoom refers to texture compaction. It is separate from mesh compaction and the frame counter for pool refusals. KeptDroppedMiB, PastTarget and OwnHeap are snapshots of counters reset by the normal reporting line. Keep raw logs with the CSV.

| Observation | Next decision |
| --- | --- |
| High ChunkSlackKiB while geometry climbs | Compare GeometryFine to Adaptive. Keep it only if headroom improves without more hitches. |
| CoveredKiB close to OccupiedKiB but SparseHeldKiB much larger over time | Check idle mapping retirement and pending releases. |
| StreamedMiB repeatedly climbs as GeometryMiB stays level | Investigate texture lifetime, mip pressure, moves and drops. |
| Live and covered bytes settle after retracing the route but DXGI stays high | Compare copies, unaccounted memory and free heaps before attributing a leak. |
| Better headroom alongside worse P95, waits, flicker or late textures | Compare Control. Reject the setting if memory savings damage frame pacing or visual quality. |
| Comfortable headroom but mesh timing remains high | Compare MeshDelta. GPU cost may still dominate after memory pressure falls. |

## Repository review

The review covered reachable Vodka, Legacy, LARP, NoMesh and RDNA forks, including related commits, proposals, README recommendations and the pinned implementation. Some matches were duplicated or inaccessible. The following comparisons affected this design. No unverified third-party executable or shader bundle was imported.

- [Vodka planning proposal](https://github.com/skuza-oss/vodka/pull/4269) distinguishes planning from system accounting. Patrick keeps the real budget and plans more conservatively because the observed card already overshot it.
- [NoMesh LowSpec](https://github.com/sazory28/vodka-nomesh-lowspec), [RDNA](https://github.com/VGLALALA/vodka-rdna/commit/4501acc702f509249cf33fb4928ef176e23bdd59) and [Legacy RDNA1](https://github.com/Fabrizio-Franco1405/Vodka-Legacy-RDNA1) informed checks of buffer pooling, granularity and eviction. Test 9 already logged unmap eviction, 32 MiB top texture blocks and copy reuse. Preserve these before measuring changes.
- [Vodk-NextGen](https://github.com/nastyqc/Vodk-NextGen) suggested reducing the inactive cache ceiling under pressure. [PERSIA-DZ](https://github.com/persia-dev-dz/PERSIA-DZ) motivated earlier admission control and cold reclamation. Its aggressive 6 GB limits were not adopted.
- [Vodka AMD](https://github.com/Momenzi/Vodka_AMD) inspired the separate 4 MiB geometry heap experiment. Use the pinned runtime's existing chunk sizing switch. RDNA2 hardware ray tracing and [RT slab changes](https://github.com/VGLALALA/vodka-rdna/pull/395) do not address the observed zero RT slab use. The pinned allocator explicitly documents a prior regression from fullest-first geometry packing, so it stays off.
- [Vodka Slim](https://github.com/pitxyqq/vodka-slim) changes empty texture reserve. In this code the reserve also determines when to shed cached mips, so blindly halving it could delay retirement. [Legacy](https://github.com/cgz12345/vodka-legacy/pull/169) inspired the original small shadow pool fix. [LumeGX](https://github.com/gabztoo/LumeGX-RDNA1) and [Larp-Navi](https://github.com/kazin1898/Larp-Navi) were reviewed as RDNA alternatives. Retain the tested image path.

The Windows workflows verify the build, shader deployment, launcher and synthetic probe decoding. Real gameplay, image quality, VRAM savings and sustained FPS require the target GPU.
