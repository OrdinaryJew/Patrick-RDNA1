# RDNA1 VRAM experiment 03 — outdoor transition and descriptor capacity

Branch: `patrick-lighting-vram-optimization`

## User-observed scene behavior

The user confirmed that the indoor opening remains consistently at or above 20 FPS. The FPS decline occurs after leaving the indoor area, during the outdoor portion of the opening escape. This makes the indoor-to-outdoor transition the primary reproduction boundary for the next test.

## Evidence

Source files supplied for this run:
- Video: `2026-12-17 23-12-32.mp4` (3:43 capture).
- Logs archive: `Patrick-VRAM-Test(1).zip`.
- Latest runtime log: `larp-20261217-230630.log`.
- Profile manifest: `patrick-rdna1-profile-20261217-230629.txt`.

System/profile:
- AMD Radeon RX 5500 XT 8 GB; driver `32.0.21045.35002`.
- AMD Ryzen 5 3600; 32 GB RAM.
- Windows build `26300.0`.
- Runtime marker: `vodka-legacy-v0.8.8`.
- Stream budget: 2,200 MiB; card budget automatic; ShadowMode 0.
- Alias sharing, packed copies, streaming pressure, host RAM floor, buffer notes, copy timing and session watch were enabled.
- The executable's Windows FileVersion field was blank. The log identified the runtime as VODKA 0.7.6, build ID `2739c1f96376-20261216135655`. The package marker and executable/log identity therefore need to be treated separately until reconciled.

## Session-watch measurements

Dedicated GPU memory and reported DXGI budget (MiB), with the corresponding one-minute FPS:

| Active minute | Dedicated MiB | Budget MiB | FPS |
|---:|---:|---:|---:|
| 1 | 2,843 | 7,383 | — |
| 2 | 3,689 | 7,383 | — |
| 3 | 6,554 | 6,647 | 16.2 |
| 4 | 6,286 | 6,670 | 15.6 |
| 5 | 6,427 | 6,662 | 17.2 |
| 6 | 6,949 | 6,685 | 21.9 |
| 7 | 6,947 | 6,638 | 11.6 |
| 8 | 7,260 | 6,638 | 9.8 |
| 9 | 7,282 | 6,638 | 8.7 |

Minutes 3–9 averaged approximately 14.4 FPS. The brief 21.9 FPS minute did not persist. The log's final card-memory summary was 7,286 MiB against a 6,638 MiB budget, with 647 MiB reported over budget.

## Memory-category trend

- Layer pools grew from about 1,984 MiB in minute 1 to about 5,942 MiB by minute 9.
- Geometry pieces grew from about 4 MiB in minute 1 to about 1,268 MiB by minute 8/9.
- Streamed textures were about 1,176 MiB by minute 8/9, below the explicit 2,200 MiB stream category target.
- Shared alias pool was about 1,397 MiB in the first sample and remained broadly stable.
- Title memory copies were about 715 MiB and texture objects about 985 MiB near the end.

The large growth in layer pools and geometry, rather than the streamed-texture category alone, is the strongest memory investigation lead. The log does not yet prove a leak: retained live resources, delayed retirement, reusable heap slack, and scene growth remain possible explanations.

GPU-wait readings were around 0–1.1 ms in several slow minutes. VRAM budget pressure is real, but these measurements do not prove it is the sole cause of the FPS drop.

## Separate descriptor-capacity warning

Startup logged that the title requested 1,245,184 view slots while the host layout exposed 1,000,000 slots, leaving 638,402 title slots beyond the host title range. The runtime explicitly describes this as a descriptor-capacity issue separate from shader heap memory. It may cause null texture/UI views, but the log alone does not establish that it caused the FPS decline.

An upstream optional `LARP_UNCAPPED_VIEWS=1` probe is documented as a diagnostic only. It attempts a larger shader-visible descriptor heap and may fail or destabilize some drivers. It must not be enabled by default.

## Next Patrick profile changes

- Return the default stream budget to upstream automatic selection. The 2,200 MiB target was below the upstream 2,400 MiB automatic floor, yet streamed textures remained below that target while other memory categories expanded. Further reducing streaming is not currently evidence-based and risks unnecessary texture pop-in.
- Add an opt-in `-UncappedViews` switch that sets `LARP_UNCAPPED_VIEWS=1` only for a separate descriptor-capacity diagnostic run. Keep it off for normal play and preserve/restore the process environment.
- Record the runtime executable SHA-256 and byte size in each profile manifest because the Windows FileVersion field is blank and the log/package version labels have differed.

## Controlled follow-up

1. Run the unchanged normal profile with automatic stream budget and record the same opening route, especially the outdoor transition.
2. In a separate run, enable only `-UncappedViews`; do not change graphics settings or other memory controls.
3. Compare descriptor startup lines, missing textures/UI, memory trend, outdoor FPS and stability. If the probe crashes, remove the override and return to the normal profile.
4. Preserve the complete logs and manifests. Do not infer a successful fix from the descriptor warning disappearing alone.

## Engineering boundary

The Patrick bundle builder embeds the precompiled Vodka Legacy release ZIP. Changes to Patrick's PowerShell profile do not patch the upstream allocator or resource-retirement implementation. A true geometry-pool reclamation change must be made against the exact upstream source and rebuilt/tested as a separate runtime artifact. No allocator algorithm change or FPS improvement is claimed in this experiment.
