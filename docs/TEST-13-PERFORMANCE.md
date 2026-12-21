# Patrick Test 13 performance notes

## What changed the diagnosis

The Test 12 Speed capture averaged 16.38 FPS with 90.90 ms P95 and a worst local budget overrun of 462 MiB. In the scheduled demanding section it averaged 16.53 FPS during the first minute and 11.39 during the second. The earlier minute-level analysis obscured when the pager refused requests.

| Speed elapsed seconds | Average FPS | Minimum headroom in MiB | New budget refusals |
| --- | ---: | ---: | ---: |
| 290–300 | 16.09 | −109 | 0 |
| 300–310 | 12.30 | −134 | 0 |
| 310–320 | 12.03 | −394 | 0 |
| 320–330 | 11.14 | −348 | 0 |
| 330–340 | 10.83 | −359 | 0 |
| 340–350 | 11.03 | −462 | 69,289 |
| 350–360 | 10.99 | −439 | 0 |

The entire increase was observed at 346.67 seconds. The exact requests occurred between snapshots. Low frame rates were already present for several windows. Async also slowed without a recorded budget refusal. The counter covers the streaming pager and counts attempts. Repeated denials can involve the same bytes.

From seconds 300 to 340, Speed logged 14 frame intervals above the hitch threshold. Their median interval was 103.3 ms, including a median 94.1 ms in Present. The Present interval can include work queued earlier. It does not identify a specific shader or prove a display bottleneck. Test 13 includes raw hitch breakdowns so we can compare slow intervals to the Trace timing run.

## Default Core changes

1. Start from Speed with indexed compact rendering, root binding reuse, resource-specific synchronization where supported, the Test 11 alias packing search, 16 MiB top texture blocks and a requested 16-slot scratch ring on the target adapter. The runtime can fall back on allocation failure. Per-draw limits are unchanged. Speed averaged roughly 7.2 draws per batch against roughly 4.1 for both 8-slot Combined runs in the demanding section. This motivated the starting point. It does not prove that the slot count alone caused the difference.
2. Replace the long spin/yield ladder on sustained same-class refusals with four immediate retries, yields through streak 12, then a wait with a one-millisecond timeout. Matching memory releases can wake the waiting thread earlier. Generation checks and the existing wait primitives guard against racing a notification. The wait takes place after unlocking. Scheduling may extend the actual delay. Every request still goes through the original budget and ownership checks.
3. Reject impossible heap growth before consulting texture allocation statistics. Current usage, already admitted placements and request size form a lower bound. If the lower bound fits, perform the full check. This saves repeated queries without increasing the budget.
4. Try occupied edges of the first fitting free run and up to eight more runs in the same geometry buffer. Keep the original first fit when there is no suitable occupied edge. No live resource is relocated. Preserve submission and retirement checks. Use the Test 12 pressure-sensitive inactive mip ceiling and earlier idle sparse release while retaining the 1 MiB default geometry chunk. Fine tests the finer Test 12 memory policy with 16 slots.
5. When root delta writes are active, compare individual bindings once in place of first testing the entire stage and then comparing changed entries. Retain the existing pipeline identity checks and per-draw output views. Recompute separately requests the runtime's alternative indexed vertex recomputation path. Do not use Recompute as a visual baseline.
6. Track scratch buffer lifetimes through private resource tags. Count rounded committed widths once in the probe's local total, without changing the overlay's pool classes or admission decisions. A smaller accounting gap alone is not a memory saving. Compare local usage, effective budget and non-local usage directly.

## New evidence in the results archive

P13V1 joins the existing per-frame records within a single log. The raw snapshots are cumulative unless the name indicates a maximum or current amount. Delta fields show changes between adjacent snapshots. Performance windows assign an interval to its ending timestamp. They omit intervals that began before capture. Blank values indicate insufficient data. A zero is a measurement. High-frequency snapshots can still miss short spikes.

| Probe | What to check |
| --- | --- |
| BudgetBackoffs, CpuSlotBackoffs, GpuSlotBackoffs | Which wait class handled the failure. An arena-space failure can also use a wait class. |
| PoolRefusals, SpaceRefusals | Separate cumulative budget denials and arena-space failures |
| SmallPageDenied, BlockDenied, BlockDeniedKiB, LargestBlockKiB, MaxDeficitKiB | Refused new small pages, whole-map reservation demand and maximum additional room requested |
| RepeatBackoffs, MaxStreak | Same thread and class within an unchanged release generation. These do not identify the same resource. |
| WaitCalls, WaitUs, ChangedDuringWait | Cumulative worker delay and how often a matching generation changed during backoff. These include scheduling delay and can overlap across threads. |
| ChunksUndone, ReclaimRetries | Rollback work and attempts that reclaimed and retried |
| GrowthQueriesSkipped | Decisions where even the lower bound exceeded the target |
| PlacementChanges, LowFillSlackKiB | How often geometry placement changed and whether it reduced stranded space |
| MeshAccountKiB, ScratchKiB | Live tagged allocation estimate and expected scratch capacity. Do not add them together. |
| DirectSampled, IndirectSampled, MaxDirectBytes, MaxIndirectBoundBytes, Above4MiB, Above6MiB | One in 257 batches. Indirect group caps are upper bounds. Never shrink per-draw buffers based only on this sample. |
| ObservedLookupKiB, ColdLookupKiB | Long-occupied chunks with a recorded CPU geometry lookup and the subset without a recent lookup for 180 runtime frames. Approximate 512 KiB hashed address tracking with coarse timestamps. Shared buckets and cached GPU views limit precision. These numbers do not authorize eviction. |
| hitches.csv | Logged slow frames, time in presentation, GPU waits, preparation, frame pacing, copies and draw count when available |
| performance-windows.csv | FPS and frame-time distribution, headroom, logged hitches, retry intervals and deltas in each ten-second window |

## Release decision

Target 20–30 FPS indoors and 15–20 FPS in free roam and busy scenes. Faster is fine. Inspect all 12 windows per scheduled section, the lowest sustained FPS, P95 frame times and long frames. A full window requires at least 9.5 seconds of observed presents and coverage through at least 9.5 seconds into the window. ObservedMs is recorded to expose partial windows. This allows normal PresentMon startup loss at the end of a 360-second run. The Test 12 collector used a stricter 9.85 second ending cutoff. Compare old and new runs over common coverage.

A pass also requires positive local headroom in representative gameplay, no excessive migration into shared memory and no visual regression. Repeat a matched route and review any scene changes. Check capture-validation.txt and the matching launch log. A scheduled label is not a detected location. Hardware measurements are pending.
