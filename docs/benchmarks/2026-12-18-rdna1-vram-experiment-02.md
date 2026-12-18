# RDNA1 VRAM experiment 02 — 2,200 MiB stream budget

Branch: \`patrick-lighting-vram-optimization\`

## Evidence used

The previous supplied session-watch capture showed approximately 7.3 GB dedicated memory against a roughly 6.7 GB process budget. The best minute was about 20.2 FPS, followed by minutes around 9–10 FPS. Several slow minutes had low GPU wait, so the capture identifies memory pressure as a strong lead but does not prove it is the only cause.

## Changes in Patrick

- Experimental launcher now defaults to \`--stream-budget 2200\` MiB; pass \`-StreamBudget 0\` for the automatic control or \`-StreamBudget 2400\` for the upstream automatic-floor comparison.
- Explicitly enables \`LARP_ALIAS_SHARE=1\`, \`LARP_PACK_COPIES=1\`, and \`LARP_STREAM_PRESSURE=1\`.
- Preserves \`LARP_HOST_RAM_FLOOR_MB=768\`.
- Enables \`LARP_NOTE_BUFFERS=1\`, \`LARP_CARD_TIMES=1\`, and \`LARP_SESSION_WATCH=1\`.
- Writes a per-run profile manifest and restores prior process environment values after the runtime exits.

## Why 2,200 MiB

The pinned Vodka Legacy v0.8.8 \`pager.rs\` documents an automatic stream budget derived from the smaller of physical VRAM and the process budget. For a 6–8 GiB adapter with at least 4 GiB process budget, it applies a 2,400 MiB minimum. The 2,200 MiB test is intentionally below that level to test whether the title's streaming pool is contributing to the late-session VRAM growth. The tradeoff may be lower streamed texture detail or more pop-in.

The upstream \`cardmem.rs\` documents alias-pool sharing and packed small-copy heaps, selected automatically for AMD cards under 10 GiB on Windows. The profile forces those documented choices for reproducibility rather than claiming they are new allocator optimizations.

## Important limitation

Patrick's current \`Build-Patrick.ps1\` downloads and embeds the precompiled Vodka Legacy v0.8.8 release ZIP. The separate Rust workspace in this repository is not compiled into that package by this build script. This experiment therefore changes supported runtime controls and diagnostics, not the upstream allocator implementation. A true allocator/heap algorithm change requires patching the exact upstream integration source and rebuilding its Windows runtime package.

## Test matrix

1. Experimental: \`Run-Patrick-RDNA1-Experimental.ps1\` (2,200 MiB).
2. Control: same script with \`-StreamBudget 0\` (automatic).
3. Optional midpoint: same script with \`-StreamBudget 2400\`.

Keep game settings, route, driver, save/start point, and shader cache identical. Compare dedicated use vs DXGI budget, shared use, streamed texture levels, alias pool, host copy bytes, allocation records, copy-queue times, FPS, and GPU wait. Record visual changes (texture sharpness/pop-in, shadows, lighting, reflections). No test result or performance improvement is claimed until measured on the RX 5500 XT.
