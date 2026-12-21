# Test 5 — PresentMon and runtime telemetry analysis

**Date:** 2026-12-18  
**Branch:** `patrick-lighting-vram-optimization`  
**Runtime:** Vodka Legacy v0.8.8  
**Hardware:** AMD Radeon RX 5500 XT 8GB, Ryzen 5 3600, 32GB system RAM

## Files and capture validity

Test 5 package contained:
- `Patrick-Test-5-PresentMon.csv`
- `larp-20261218-005200.log`
- `patrick-rdna1-profile-20261218-005158.txt`
- `test-start.txt`

The profile started at `2026-12-18T00:51:58.8985177-05:00`, finished at `2026-12-18T00:59:37.9317066-05:00`, and recorded exit code 0. PresentMon contains 8,299 `vodka.exe` frame rows spanning approximately 7m32s. The CSV's displayed CPUStartDateTime clock is offset from the runtime log's UTC/local timestamps; elapsed intervals are usable, but absolute wall-clock alignment should not be assumed without correcting the clock offset.

## Effective profile

- Console: Xbox Series S (runtime log)
- Stream budget: automatic
- Card budget: automatic
- ShadowMode=0 (full shadows)
- Uncapped views diagnostic: off
- GPU driver: `32.0.21045.35002`
- Runtime marker: `vodka-legacy-v0.8.8`
- Runtime executable SHA-256: `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`
- Runtime executable size: 31,763,456 bytes

Important visual-quality qualification: the runtime log says the title's settings were automatically set to **FSR upscaling** and **texture detail two levels below the title's choice**. Therefore this run does not establish full-resolution/native-upscaling or unlowered texture-detail performance, even though full shadows were enabled. No manual quality reduction is recorded in the manifest; the runtime applied these settings.

## PresentMon results — vodka.exe only

8,299 frames were captured.

| Metric | Mean | Median | P90 | P95 | P99 |
|---|---:|---:|---:|---:|---:|
| Frame time (ms) | 54.47 | 52.49 | 79.50 | 85.38 | 99.58 |
| CPU busy (ms) | 18.41 | 11.26 | 33.21 | 33.40 | 52.70 |
| CPU wait (ms) | 36.06 | 43.72 | 66.03 | 72.18 | 83.30 |
| GPU time (ms) | 53.93 | 52.63 | 78.55 | 84.69 | 98.61 |
| GPU busy (ms) | 45.75 | 52.44 | 77.89 | 83.75 | 95.38 |
| GPU wait (ms) | 8.18 | 0.12 | 25.22 | 26.62 | 29.79 |
| Display latency (ms) | 59.29 | 55.65 | 83.90 | 90.59 | 112.57 |

Average FPS derived from mean frame time: **18.36 FPS**. Median frame time corresponds to approximately **19.05 FPS**. The maximum frame time was 1,968.37 ms; this extreme outlier makes percentile statistics more representative than the maximum.

### Per-minute frame-time trend

| Capture minute | Frames | Mean frame time (ms) | Approx. FPS |
|---:|---:|---:|---:|
| 0 | 1,751 | 34.27 | 29.2 |
| 1 | 1,131 | 53.08 | 18.8 |
| 2 | 1,016 | 59.04 | 16.9 |
| 3 | 1,172 | 51.21 | 19.5 |
| 4 | 1,189 | 50.47 | 19.8 |
| 5 | 841 | 71.33 | 14.0 |
| 6 | 711 | 84.33 | 11.9 |
| 7 | 488 | 65.67 | 15.2 |

The first capture minute is substantially faster than the later minutes. Performance degrades into minutes 5–6 and partially recovers in minute 7. The whole-run average of 18.36 FPS hides this time-dependent deterioration.

## Runtime telemetry and memory findings

The runtime's session-watch and card-memory summaries show a pronounced scene transition and renewed memory pressure.

- At the first session-watch sample, card use was 3,036 MiB against a 7,383 MiB budget.
- At scene break 1, the preceding interval was 20.1 FPS with 1.4 ms/frame GPU wait; after it, 13.8 FPS with 1.0 ms/frame GPU wait. The retirement queue increased by 1,251 objects. Streamed textures fell by 661 MiB while card use fell by 433 MiB, but title memory copies rose by 37 MiB and texture objects by 34 MiB. This is a scene transition with multiple simultaneous changes, not proof of a leak.
- At the minute-2 sample, runtime-reported FPS was 15.9 and GPU wait 0.8 ms/frame. Card use was 6,479 MiB, budget 6,630 MiB, and shared GPU memory 1,653 MiB.
- At the minute-5 sample, card use reached 7,065 MiB against a 6,630 MiB budget; streamed textures were 1,191 MiB and geometry pieces 1,140 MiB.
- At scene break 2, FPS changed from 20.0 to 14.4, with GPU wait moving from 0.1 to 0.7 ms/frame. Card use increased by 747 MiB; streamed textures increased by 494 MiB, geometry pieces by 344 MiB, and retirement queue objects by 299.
- At minute 6, runtime reported 13.9 FPS and 1.3 ms/frame GPU wait, with 7,161 MiB card use against a 6,630 MiB budget and 2,019 MiB shared GPU memory.
- At minute 7, runtime reported 11.9 FPS and 0.4 ms/frame GPU wait, with 7,148 MiB card use and 2,056 MiB shared GPU memory.

Card-memory manager summary counters show it was active but did not enforce a hard cap:
- At a later summary, `card_mb=7175`, `budget_mb=6630`, and `over_budget_mb=545`.
- At that summary, 900/900 budget samples were over target and at budget; 11,265 copies had been moved, totaling 1,518 MiB; 66 were dropped and 369 had no room.
- These mechanisms can move pressure into system/shared memory and cause copy/eviction work; they do not guarantee that physical dedicated-memory use stays below the reported DXGI budget.

## Interpretation

1. **GPU execution remains a strong performance lead.** Median GPU busy was 52.44 ms and median GPU time 52.63 ms, while median GPU wait was only 0.12 ms. In the slow sixth minute, mean GPU busy was 83.26 ms and mean GPU wait 0.67 ms. This pattern is consistent with substantial GPU execution workload rather than the GPU simply sitting idle behind a long present queue. It does not identify the expensive rendering pass or rule out driver/compositor effects.
2. **VRAM pressure is also present and may compound the slowdown.** Dedicated card use exceeds the 6,630 MiB budget in later samples, while shared GPU memory and copy/eviction activity rise. However, the scene-break data and low GPU-wait samples do not prove that VRAM pressure alone causes the FPS decline.
3. **The Test 5 average is higher than Test 4's recorded average, but this is not a controlled A/B result.** Test 4 averaged about 16.26 FPS, with 62.08 ms median frame time and 61.29 ms median GPU busy. Test 5 averaged 18.36 FPS, with 52.49 ms median frame time and 52.44 ms median GPU busy. Different capture conditions, scene composition, and runtime-applied FSR/texture settings prevent attributing the difference to a Patrick change. No renderer or allocator source change was made between these measurements.
4. The log contains a PowerShell `NativeCommandError` wrapper around native process output, but the manifest records exit code 0, the runtime initialized, and no panic or device-removed event was found in the inspected log.

## Recommended next experiment

Run a controlled repeatable route and capture PresentMon plus the Patrick runtime log for the same interval. Keep console profile, route, duration, camera direction, and graphics settings fixed. Record the title's actual upscaler and texture-detail settings before starting; do not compare runs with different automatic quality changes as if they were identical. Preserve full shadows and do not lower visual quality to chase FPS.

For the next capture:
1. Record a short warm-up separately, then capture the same repeatable gameplay segment for at least 5 minutes.
2. Capture PresentMon and runtime telemetry concurrently; save the profile manifest and note the exact start/end of the gameplay segment.
3. Exclude menus, loading screens, and shutdown from the gameplay comparison.
4. Compare per-minute GPU busy/GPU time, GPU wait, frame-time percentiles, dedicated/shared memory, streamed texture and geometry pools, and card-memory move/drop/no-room counters.
5. If GPU execution remains dominant at comparable quality, profile individual rendering passes and shader workload on RDNA1 before changing swapchain or memory policy. If memory pressure tracks the slowdown, isolate the allocation/streaming behavior with a targeted experiment.

**Conclusion:** Test 5 strengthens the case for a combined GPU-workload and VRAM-pressure investigation. It does not validate a runtime fix, prove a leak, or establish that present pacing alone is the root cause. No code or visual-quality change is claimed by this report.
