# Patrick Test 12 measurement and change notes

## Release criteria

Target 20–30 FPS indoors and 15–20 FPS in free roam and demanding areas on the RX 5500 XT 8 GB. Faster frames are welcome. A sustained 20 FPS needs 50 ms per frame. A sustained 15 FPS needs about 66.7 ms. For release review, check every complete 10-second window against its section floor and look at P95, P99 and the share of frames finishing inside each time budget. Include all 12 windows per section and repeat the route. This is a proposed way to assess consistency.

Require positive local headroom throughout representative captures and inspect non-local usage, copy queue waits and stutter. Sampling can miss brief spikes. A clean trace still needs a visual check for flicker, texture pop-in, missing objects and lighting changes. No hardware pass is implied by a successful build.

## Baseline measurements

The five Test 11 captures used matching settings hashes. Recalculating 10-second windows from PresentMon gives the following whole-run comparison. Counts cover full windows only. The old runs have different lengths and no location labels. Neither FPS column assigns a window to a game location.

| Profile | Windows | At least 20 FPS | At least 15 FPS | Touched budget | Lowest window FPS |
| --- | ---: | ---: | ---: | ---: | ---: |
| Balanced | 39 | 6 | 25 | 16 | 11.78 |
| Control | 56 | 10 | 40 | 19 | 11.10 |
| Blocks32 | 37 | 5 | 22 | 16 | 9.96 |
| NoPack | 36 | 5 | 18 | 19 | 9.42 |
| NoReuse | 36 | 5 | 22 | 18 | 11.02 |

For Balanced the median window FPS was 14.00 when at least one memory snapshot met or exceeded budget and 16.80 otherwise. Scene complexity can drive both. At 09:29:04 UTC, graphics queue time was 81.35 ms. Mesh raster, compute and compaction accounted for 18.047, 16.357 and 2.433 ms in that interval. Getting from 81.35 to 66.67 ms would require saving about 14.7 ms in a comparable interval. Removing instrumentation alone is unlikely to do that.

The earlier observed difference of 1,230 MiB between selected pool totals and local usage included free heap capacity. For example, a separate session sample showed 1,099 MiB outside tracked pools with 160 MiB free inside them. Test 12 reports the gap after including tracked free space. Differences can reflect asynchronous sampling, dedicated allocations, external allocations, or accounting. Do not treat the gap as immediately recoverable.

## Runtime changes

* Preserve the Test 11 Balanced shader path, 16 MiB top texture blocks, root graphics settings, copy reuse, pressure controller and alias search. The physical order saved about 182 MiB in Test 11. Three additional physical grouping orders compete with that result on large pools. The same overlap and alignment checks apply. No savings are assumed in advance.
* On the tight GeometryFine path, halve the sparse allocation unit from 1 MiB to 512 KiB. The old 1 MiB override remains the input. Confirm the effective size with the runtime line containing chunk_kib. The logical addresses and draw ranges stay unchanged. More mappings may cost CPU time.
* Under strong pressure, allow idle sparse mappings with no users to retire after 200 ms instead of 500 ms. Preserve queue ordering, reference ownership and fences. Long-lived allocations may still be in use and are never force-released solely because of age.
* Gradually reduce the inactive mip cache ceiling with headroom, preserving explicit overrides. Leave active mip selection under the existing streaming policy. This can help around transitions. The earlier peak had very little cached data left, so this is unlikely to solve the peak by itself.
* For the 16-slot adapter path, try eight existing scratch slots. At 8 MiB output and 2 MiB compact data per slot, estimated scratch goes from 162 to 81 MiB. Per-draw capacity is unchanged. Earlier batch flushes can offset the benefit. Compare Wide against Combined.
* Reuse unchanged root bindings. Request the runtime's scoped barriers when resources are known, with global fallback. Check resource identity before issuing repeated descriptor queries. Reduce GPU timestamp diagnostics on performance runs. Trace restores detailed timing with the Combined features.
* Async separately requests the existing private texture upload path. The runtime checks batch completeness and prior exposure. Its benefit depends on how often the captured workload meets those checks. Revert to Combined if texture issues appear.

## Reading the archive

Start with active-profile.txt and capture-validation.txt. Each runtime retains earlier logs. Use the capture window and matching launch for comparisons. A partial run or a load screen in the measured section should be flagged before comparing.

| File | Use |
| --- | --- |
| route-summary.csv | Scheduled sections, complete window counts, windows at the FPS floor, minimum FPS and local headroom. Only present for the timed route with complete windows. |
| performance-windows.csv | FPS, P95, P99, frames under 50 ms and 66.67 ms, counts of long frames, and approximate per-window VRAM correlation |
| frame-summary.csv | Entire run and one-minute frame statistics |
| vram-probes.csv | Per-log, per-frame joins of geometry, resident memory, copy and controller samples |
| vram-summary.csv | Per-log peak pressure and related allocations. Check Scope before interpreting. |
| gpu-samples.csv | Available GPU timings, session retirement queue objects, unretired submission tags and graphics fence backlog |

PresentMon time is relative to the first accepted present. Probe time is relative to capture start. Window correlation is approximate. The route labels follow a schedule and cannot detect your location. Unlabelled captures still retain the per-window metrics. Incomplete windows and zero-probe windows are not evidence of meeting a target.

## New P12V1 fields

* TrackedLocalKiB includes tracked free heap memory. LocalGapKiB and TrackedExcessKiB report either direction of the difference against OS local usage. TrackedPcKiB is the runtime's tracked PC-side memory. NonLocalMiB measures a different quantity.
* StreamFreeKiB, MediumFreeMiB, TargetFreeMiB, SmallFreeMiB, LargeFreeMiB and HugeFreeMiB show overlapping views of pool slack. TrimmedTotalKiB counts empty texture blocks returned by the trim path.
* LowFillSlackKiB is unused capacity in occupied sparse chunks filled to at most 25%. LongOccupiedKiB counts occupied units in chunks that stayed nonempty for at least 300 runtime frames. Occupants can change. This is not a last-access timestamp.
* RestingUnitsKiB tracks released suballocated geometry waiting for settlement. OutstandingUploadKiB counts pending and preparing geometry upload bytes. SettledTotalKiB counts settled geometry units over the life of the process. Missing or contended samples are left blank.
* ScratchKiB and MeshSlots report runtime scratch estimates. Compare differences in DrawsBatchedTotal and BatchesTotal to estimate average batch size between samples. ScopedTotal, GlobalTotal and RootSkippedTotal count selected mesh synchronization and binding decisions. HostMs is a runtime clock.
* Compare cumulative counters only within a launch. Never add recycled, retired or trimmed byte totals to the instantaneous headroom measurement.
