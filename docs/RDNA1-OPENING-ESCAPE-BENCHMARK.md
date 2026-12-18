# Patrick RDNA1 Benchmark: Opening Escape

## Purpose

Use the game's opening escape sequence as Patrick's repeatable benchmark. It can be replayed from a fresh game if the save or settings are reset. The target is a sustained 20 FPS on an AMD Radeon RX 5500 XT 8 GB while preserving the highest practical visual accuracy.

This is a benchmark protocol, not a claim that the current runtime already achieves the target.

## Test system

Record the exact GPU driver, Patrick commit, bundled Vodka/LARP runtime version, Windows version, and game build for every run. Current reference system: Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM.

## Controlled settings

For comparisons, keep resolution, FSR mode/sharpness, texture quality, shadow quality, other graphics settings, display mode, and game build identical. Start with the known test configuration: 1280x720, FSR enabled, textures two levels below maximum. Record all settings rather than assuming they persist after a reset.

Do not change StreamBudget, CardBudget, residency environment variables, shader overrides, or graphics settings mid-run. Change one variable between benchmark runs.

## Route and timing

1. Start a new game and use the opening escape sequence as the benchmark scenario.
2. Begin recording at the first controllable gameplay moment. Note the timestamp.
3. Follow the same intended escape route and actions each run. Avoid optional detours, pausing, opening menus, or changing settings during the measured section.
4. Continue through the indoor opening, exit to the street, and the initial outdoor escape/driving section shown in the reference capture.
5. Record at least 10 minutes of active gameplay if the sequence permits. If the scripted sequence ends sooner, record the entire sequence and then continue the same route/area for a fixed additional period.
6. Allow initial pipeline compilation to finish before collecting the measured run. A first-ever shader compilation run is a warm-up, not a performance result.

If a reset changes the opening sequence or checkpoint, document the exact start point and route so subsequent runs can match it.

## Measurements

Capture the on-screen overlay and retain the complete LARP log. For each run, record:
- Average and 1% low FPS if available; otherwise minute-by-minute FPS from session watch.
- GPU wait time per frame.
- Dedicated GPU memory in use and the reported DXGI budget.
- Shared GPU memory in use.
- Patrick/LARP memory categories: streamed textures, texture objects, geometry pieces, title memory copies, alias pool, and free heap headroom.
- Stutter, texture pop-in, flicker, missing shadows, lighting/reflection errors, and visible quality loss.
- Pipeline compilation activity and any warnings/errors.
- Large host buffer/texture allocation records and copy-queue transfer timing when the experimental memory profile is used.

## Pass criteria

A run passes the performance target when active gameplay sustains at least 20 FPS across the measured section, without progressive degradation, severe stutter, or growing memory pressure that causes later FPS collapse.

Visual quality is evaluated separately. Prefer the configuration with the best lighting, shadows, reflections, and texture detail that still meets the sustained 20 FPS target. Do not count a brief 20 FPS peak as a pass.

## Current baseline from the December 17/18 test log

The supplied session-watch log reported a best minute of 20.2 FPS, followed by later minutes around 9–10 FPS. Dedicated memory rose to approximately 7.3 GB while the reported budget was approximately 6.7 GB. This indicates the current test did not meet the sustained 20 FPS target and that memory pressure remains a key investigation area. GPU-wait values were low in several slow minutes, so the data does not establish that VRAM pressure alone caused the FPS decline.

## Experiment 02: lower streaming budget and expose large allocations

The next test profile defaults to a 2,200 MiB stream budget, with the card budget left automatic. This is below the pinned Vodka Legacy v0.8.8 automatic 2,400 MiB minimum used on 6–8 GiB adapters with sufficient process budget. The experiment is intended to lower title streaming pressure and expose whether large host allocations or copy-queue traffic correlate with later frame-time degradation.

The profile explicitly enables alias-pool sharing, packed small copies, and adaptive streaming pressure. Upstream already selects these automatically for supported small AMD cards; the explicit settings make the run reproducible. It also enables large-buffer/texture notes, copy-queue timing, and session watch. The 2,200 MiB setting may reduce texture detail or increase pop-in, so compare visual quality separately from performance.

Run the same opening route at the same settings twice after shader warm-up. Then run \`-StreamBudget 0\` as the automatic-budget control. Do not change multiple variables between those runs. The profile writes a local manifest in the runtime logs folder; preserve it with the complete runtime logs.

## Comparing builds

Use the same route, save/start state, settings, driver, and measurement duration. Run each build at least twice after shader warm-up. Compare the minute-by-minute results and memory trends, not only peak FPS. Keep a copy of each run's log and note the exact Patrick commit and runtime build used.

## Safety and reproducibility

Back up saves before testing. Do not delete game saves or settings as part of the benchmark. Keep an untouched copy of the original configuration. A benchmark reset should use a fresh game start only when needed, not destructive cleanup of the user's existing files.
