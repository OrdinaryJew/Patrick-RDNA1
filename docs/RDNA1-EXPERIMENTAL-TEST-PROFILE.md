# Patrick RDNA1 experimental memory profile

This is a deliberately aggressive, reversible memory experiment for the RX 5500 XT 8 GB. It changes supported runtime launch controls; it does not modify the upstream allocator binary.

## Why this experiment exists

The supplied session-watch baseline reached approximately 7.3 GB dedicated use against a reported 6.7 GB process budget. The best minute was about 20.2 FPS, but later minutes fell to roughly 9–10 FPS. Several slow minutes had low GPU-wait values, so the capture does not prove that VRAM alone caused the FPS collapse.

The pinned Vodka Legacy v0.8.8 source documents these relevant memory paths:

- \`--stream-budget\` lowers the title's streaming pool budget. On 6–8 GiB adapters, the automatic path uses at least 2,400 MiB when the process budget is at least 4 GiB. A 2,200 MiB explicit budget is an intentional test below that automatic floor; it should reduce streaming pressure, but can lower texture detail or increase pop-in.
- \`LARP_ALIAS_SHARE=1\` makes host copies of the title's alias pool share memory.
- \`LARP_PACK_COPIES=1\` packs small host copies into shared heaps. Upstream selects this automatically for AMD adapters below 10 GiB on Windows; forcing it makes the test explicit.
- \`LARP_STREAM_PRESSURE=1\` enables adaptive texture-band reduction on known cards below 10 GiB. This is normally enabled by default for this adapter class; forcing it ensures the experiment is reproducible.
- \`LARP_HOST_RAM_FLOOR_MB=768\` preserves the upstream guard against making optional host copies when less than 768 MiB of physical RAM is free.

References: [Vodka Legacy v0.8.8 pager](https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/larp/crates/larp-gpu/src/pager.rs), [card memory policy](https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/larp/crates/larp-gpu/src/cardmem.rs), [host memory guard and diagnostics](https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/larp/crates/larp-gpu/src/host.rs).

## Diagnostics enabled

The profile also enables:

- \`LARP_NOTE_BUFFERS=1\`: logs host buffers/textures at or above the upstream diagnostic threshold, helping identify large retained allocations. This can make logs larger and adds diagnostic overhead.
- \`LARP_CARD_TIMES=1\`: records copy-queue transfer activity.
- \`LARP_SESSION_WATCH=1\`: records frame-rate and memory-pool samples.

A small profile manifest is written to the runtime \`logs\` folder with timestamp, runtime marker, executable version, GPU/driver, stream/card budgets, and all forced environment values. The profile restores the caller's previous process environment after the runtime exits.

## Run

Rebuild Patrick first so the runtime is refreshed from the pinned v0.8.8 package. Then run:

\`\`\`powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1"
\`\`\`

For the automatic-budget comparison:

\`\`\`powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -StreamBudget 0
\`\`\`

For a comparison at the upstream 2,400 MiB floor:

\`\`\`powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -StreamBudget 2400
\`\`\`

Do not change resolution, FSR, texture quality, route, or driver between these runs. Let shader/pipeline warm-up finish before measuring. Keep the same save/start state.

## Expected tradeoff and rollback

This profile may reduce streamed texture detail, particularly at distance, and can increase pop-in. It does not disable full shadow meshes or force system RAM to act as VRAM. To roll back, use the ordinary Patrick launcher or run the script with \`-StreamBudget 0\`; the environment overrides are temporary and are restored when the process exits.

The current build script embeds the precompiled upstream runtime. Editing Patrick's separate Rust workspace does not change that embedded binary unless the build pipeline is explicitly changed to compile and package the matching upstream source. This profile intentionally uses supported v0.8.8 controls instead of pretending a launcher change patches the allocator.
