# RDNA1 benchmark run 03 — 2,200 MiB stream-budget profile

- Date submitted: 2026-12-17 (local time); runtime log timestamps roll into 2026-12-18 UTC.
- Branch under test: \`patrick-lighting-vram-optimization\`
- Runtime marker: \`vodka-legacy-v0.8.8\`
- Runtime build ID: \`2739c1f96376-20261216135655\`
- GPU: AMD Radeon RX 5500 XT (8 GB; runtime reports 8,151 MiB dedicated)
- Driver: \`32.0.21045.35002\`
- CPU: AMD Ryzen 5 3600
- OS: Windows build 26300
- Profile manifest: \`patrick-rdna1-profile-20261217-230629.txt\`
- Stream budget: 2,200 MiB; card budget automatic; ShadowMode=0.
- Profile environment: alias sharing, packed copies, streaming pressure, 768 MiB host-RAM floor, allocation notes, card timing, session watch enabled.
- Exit code: 0.
- Video: 223 seconds. The clip shows the opening indoor sequence and outdoor driving.

## Performance result

The first two session-watch intervals were loading/transition time ("no second of it in the world"). Active-world minute results:

| Minute | FPS | GPU wait |
|---:|---:|---:|
| 3 | 16.2 | 1.1 ms |
| 4 | 15.6 | 0.1 ms |
| 5 | 17.2 | 0.0 ms |
| 6 | 21.9 | 0.1 ms |
| 7 | 11.6 | 0.9 ms |
| 8 | 9.8 | 1.0 ms |
| 9 | 8.7 | 1.1 ms |

Mean across these seven active minutes: approximately 14.4 FPS. One minute briefly exceeded 20 FPS, but the run did not sustain 20 FPS. Performance declined sharply after minute 6.

## Memory result

- At active minute 3: dedicated use 6,554 MiB against a 6,647 MiB budget.
- Minute 6: dedicated use 6,949 MiB against a 6,685 MiB budget.
- Minute 8: dedicated use 7,260 MiB against a 6,638 MiB budget.
- Minute 9: dedicated use 7,282 MiB against a 6,638 MiB budget.
- The card-memory summary near the end reports 7,286 MiB in use against 6,638 MiB budget, with approximately 647 MiB over budget.
- Shared GPU memory reported by session watch rose from 1,567 MiB at minute 3 to 1,934 MiB at minute 9.
- Layer pools on card rose from 5,245 MiB at minute 3 to 5,942 MiB at minute 9.
- Streamed textures were 1,176 MiB at minute 8/9; this is below the 2,200 MiB category target. The lower stream target therefore did not prevent total card-memory pressure.
- Geometry pieces rose from 4 MiB at minute 1 to 1,268 MiB by minute 8/9. Texture objects were around 985 MiB and title memory copies around 715 MiB at minute 9. These categories, plus the alias pool, are now important investigation targets.

## Warnings and diagnostic findings

1. At startup, the title view-descriptor heap is insufficient: requested count 1,245,184, available end 606,782, missing 638,402. The log explicitly says this can cause title textures/UI to read null and is separate from shader-heap memory. This is a descriptor-capacity problem, not proof of VRAM exhaustion; it may explain visual corruption or missing views.
2. The runtime reports streaming-pressure events and lowers far-streamed texture quality.
3. Numerous frame-interval hitch warnings occur during the early transition and active gameplay.
4. Later card-memory summaries report over-budget memory (up to 647 MiB).
5. Large host allocation notes are not present in the log despite the profile manifest declaring \`LARP_NOTE_BUFFERS=1\`; verify whether the diagnostic switch is honored by this exact runtime build before relying on it.
6. Card transfer timing is present. The log records high copy counts and queue wait/transfer breakdowns; correlate these with hitch timestamps in the next analysis rather than assuming copy traffic is the cause.

## Interpretation

This is a partial improvement by user observation, but it is not a sustained-performance pass. The 2,200 MiB streaming target is active (runtime reports a 2,200 MiB category target), yet streamed textures are not the dominant remaining category at the end of the run. Total dedicated use still exceeds the DXGI budget. Geometry pieces grew substantially, and title memory copies and texture objects remain large. The next engineering investigation should focus on the growth/lifetime of geometry allocations, resource retirement/aliasing, and descriptor heap capacity, while retaining a controlled stream-budget comparison. Do not simply lower the stream target again without testing: that risks visible texture degradation while leaving the dominant memory growth untouched.

Low GPU-wait measurements in several slow minutes mean VRAM pressure is correlated with the FPS decline but is not established as its sole cause. No performance improvement beyond the user's qualitative observation is claimed.

## Next test / engineering questions

- Verify whether the runtime build actually honors \`LARP_NOTE_BUFFERS=1\`; if not, identify the correct diagnostic flag in the pinned source.
- Instrument geometry-piece allocation, retirement, and pool residency deltas by frame/scene.
- Trace title memory copies and determine whether they duplicate resources that could share backing allocations.
- Investigate the title view descriptor heap sizing/capacity independently from shader heap and VRAM allocator.
- Keep the same opening route and graphics settings for the next A/B run. Compare 2,200 MiB against automatic stream budget only after confirming the profile settings in the log.
