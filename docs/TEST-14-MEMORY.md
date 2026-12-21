# Patrick Test 14 memory and performance notes

## What would count as a win

Measure 20 FPS average indoors, 25 FPS indoor peak in a full second, 20 FPS average in actual free roam, and separately record the demanding area. For this test the proposed memory goal is at least 512 MiB of local headroom throughout sampled play. Check shared memory, frame time, missing surfaces and pop-in too. Repeat the same save and route before deciding.

Test 13 Async reached 6,794 MiB against 6,357 MiB during the capture. At that point the 512 MiB goal would require recovering 949 MiB. Of 96 periodic samples, 95 were below the desired cushion. This is a sample count, not a time percentage. At the worst sample the inactive texture cache held 1 MiB, tracked geometry accounted for 1,269 MiB and streamed textures 1,169 MiB. The roughly 904 MiB gap between DXGI and tracked allocations is unattributed. It is unsafe to treat that entire gap as reclaimable. The previous free-roam label came from seconds 120 through 240 regardless of the actual location.

## What changed

* Start with asynchronous texture uploads plus the Fine geometry and alias policies. The default keeps full mesh draw capacity and the 16-slot preference. No changes to lighting, mesh generation or replacement shaders.
* For automatic emulated mesh on the 7–8 GiB path, estimate the in-world budget from the launch budget minus 1,024 MiB, leave 512 MiB and take one fifth as the category scaling input. Limit it to 1,024–1,280 MiB and never raise a smaller request. At a 7,383 MiB launch budget this gives about 1,169 MiB versus 1,792 MiB previously. This scales selected categories only. It does not guarantee a corresponding reduction in local allocations. Preserve explicit budgets, small categories, mandatory loads and the native total pool.
* Use the existing DXGI frame sample. When projected room falls below 512 MiB, use the existing maximum streaming pressure earlier. Apply at most 256 MiB of predicted loss with 7/8 decay. Require 45 consecutive samples above 768 MiB to relax the extra pressure. The existing streaming ramp and cooldown still apply. The margin starts at 13%. Automatic texture and object detail may drop sooner as the world loads. Look for blurry nearby surfaces, object pop-in and reload stutter.
* Rank both edges of up to nine free spans in the first fitting buffer. Prefer filling a live 512 KiB chunk. Fall back to the original fit. Sparse retirement shortens to 100 ms at maximum pressure for already idle chunks. The CPU lookup age never authorizes a release.
* Request 8 MiB texture blocks, reduce inactive cache ahead of pressure, and shorten the empty-copy slab sweep threshold when at budget. No live resources are discarded. Aggressive cleanup can increase reallocation work.
* Shared is an experiment with small uploaded copies. Only 64 KiB padded allocations on the ordinary non-direct path qualify. Existing system-memory placement must succeed or local allocation takes over. The cumulative payload ceiling is 128 MiB. Skip when shared pressure is signalled, the RAM gate is low or available RAM or commit space is below 6 GiB. The cap excludes heap padding. PCIe traffic can be expensive.
* Ring12 tests a 12-slot preference on the normal 16-slot path. The eight-slot fallback and per-draw output bounds are retained. At the typical pool sizes this reduces requested scratch by 40.5 MiB. Actual residency and batching costs require measurement.

## Read the data

The [standard Test 14 procedure](../README-TEST14.md) records one untimed session from launch through exit. Use `active-profile.txt` for the profile and `performance-windows.csv` for unlabeled windows. StartSecond is relative to the first valid primary-chain present. TraceOffsetMs accounts for the delay to that present when matching memory samples. The capture clock is approximate. Automatic runs do not produce all-scenes.csv.

Each manual segment has its own clock. Use all-scenes.csv for a quick comparison. In the raw per-scene files use the rows with a populated CaptureSecond. Logs can include earlier runs. Scene labels are supplied by the tester. Old -Route labels have LabelSource Schedule and should never be treated as observed gameplay locations.

* Average FPS uses the primary swap chain and the longer of elapsed time including the initial interval and the sum of valid intervals. Peak1sFPS counts presents in the busiest complete non-overlapping second. Worst1sFPS includes empty seconds. Frame gaps, P95 and P99 frame times, frames over 100 ms, GPU busy time and CPU time in Present are reported separately. GPU busy time may overlap other work. PresentMon reports application presents, which may differ from frames displayed.
* Each P14V1 packet covers frame samples since the last report. Ticks, Below512Ticks, AtBudgetTicks, LowMiB, PeakMiB, ProtectTicks and BurstMiB expose pressure and short spikes. AtBudget includes equality. Below512 includes over-budget ticks. LowMiB and PeakMiB may occur at different times. Scene totals use intervals ending inside the capture whose timing fits the capture clock. Expect incomplete edges. SampledSeconds estimates coverage from packet spacing. Missing intervals cannot prove a pass.
* ChunkOpens and ChunkCloses count occupancy transitions, including rollbacks. DenseRedirects counts changes from first fit. SharedAdmittedKiB and SharedFailures count cumulative successful payload and allocation failures. SystemCopiesKiB and SystemUploadsKiB give the tracked PC totals. AvailableRamMiB and CommitRoomMiB come from the OS and are zero if unavailable.
* Batches1to8, Batches9to12 and Batches13Plus use the existing one-in-257 sampling. Indirect size is an upper bound. CategoryMiB is the requested scaling target. Compare actual streamed and geometry totals, reloads, denial counts, slack, and shared growth. A higher rejection count can include repeated attempts.
* Trace enables card timings. gpu-passes.csv includes named GPU work, ms per frame and longest stretch from each report. Times correspond to reporting intervals ending at the given UTC time. Some rows overlap, especially queue waits. Missing passes may fall outside the heaviest set. Compare Trace against itself because instrumentation adds work.

## Repository review

GitHub repository discovery included Vodka, LARP, RDNA1, AMD, VRAM and Legacy forks. The grouped VRAM commit searches covered 498 distinct candidate repository names and returned 98 distinct commit IDs after deduplication. This was a search of indexed history, not a line-by-line review of all forks. The following were especially relevant.

* [Vodka geometry packing](https://github.com/skuza-oss/vodka/commit/a9d7e41c894db2205caf50cf217760f0211c36b4) informed the bounded search. A global fullest-first scan would increase allocation cost.
* [Copy slab reuse](https://github.com/skuza-oss/vodka/commit/f6426ea6c25a5420dbd9cba92f634add49c36140) already exists in the baseline. Keep zero-fill and retirement rules.
* [VRAM knobs](https://github.com/paulotoddy234-coder/larp-pascal-gtx1050ti/commit/a1d6c2e6eedc1826cd6ac79aaaf7c5010a0405e6) motivated isolating slot count from per-draw capacity.
* [Heap cooldown and sparse granularity](https://github.com/HANDOFLORDD/SIIXSEEEVEN/commit/25aa5b20d9d4529bc4a62d7ebd9e9a6e0ff583b9) illustrate why reclaiming hot spares can backfire. Keep earlier cleanup pressure-dependent.
* [Vodka worker A/B](https://github.com/skuza-oss/vodka/commit/bf7b00e3fb6055c3232dd21cad9455ba30e12781) argues against blanket worker throttling on an 8 GB card. No such limit was added.

The candidate uses the pinned Legacy and Vodka source and Patrick's eight ordered patches. The Windows suite and packaging checks do not measure gameplay or establish an FPS or VRAM improvement.
