# Test 3 — card-budget pressure and frame-pacing pivot

Date: 2026-12-18
Branch: `patrick-lighting-vram-optimization`
Hardware: AMD Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM
Runtime marker: Vodka Legacy v0.8.8
Runtime executable SHA-256: `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`
Runtime executable size: 31,763,456 bytes

## Test identity and integrity notes

Files supplied:
- `patrick-rdna1-profile-20261218-000856.txt`
- `larp-20261218-000858.log`
- Video: `2026-12-18 00-10-26.mp4` (1920×1080, 30 fps, 459.7 seconds)

The manifest confirms:
- Started: 2026-12-18 00:08:57 local
- Finished: 2026-12-18 00:18:16 local
- `StreamBudgetMiB=automatic`
- `CardBudgetMiB=5600`
- `ShadowMode=0` (full shadows)
- `UncappedViewsDiagnostic=False`
- GPU: RX 5500 XT; driver `32.0.21045.35002`
- Exit code 0

The runtime itself reports `console Xbox Series S`, so the target profile was Series S. The profile manifest supplied with this run does not contain the `Console=` field added to the current branch script; use the runtime log as the evidence for this run's console target. The log also prints an upstream build label `Series X 1.0.2.1`; this is a build string, not the selected title console profile.

PowerShell captured a native-process stderr line as a `RemoteException` while piping output through `Tee-Object`. The manifest records exit code 0 and the runtime proceeded to initialize, so this is not evidence that the game launch failed. It should be cleaned up separately in the launcher logging path if reproducible.

## Session-watch results

| World minute | FPS | GPU wait (ms/frame) | Dedicated card use (MiB) | DXGI budget (MiB) | Shared GPU use (MiB) |
|---:|---:|---:|---:|---:|---:|
| 1 | 21.9 | 0.4 | 6,190 | 6,665 | 1,307 |
| 2 | 14.9 | 0.7 | 6,578 | 6,613 | 1,713 |
| 3 | 14.4 | 0.1 | 6,399 | 6,540 | 1,752 |
| 4 | 17.5 | 0.0 | 6,570 | 6,614 | 1,773 |
| 5 | 15.3 | 0.6 | 6,718 | 6,634 | 1,812 |
| 6 | 10.9 | 1.3 | 7,282 | 6,613 | 2,005 |
| 7 | 9.0 | 0.5 | 7,297 | 6,613 | 1,947 |
| 8 | 7.4 | 1.2 | 7,408 | 6,611 | 1,961 |
| 9 | 10.8 | 1.0 | 6,698 | 6,531 | 1,968 |

Best reported minute: 17.5 FPS. Performance fell to 7.4 FPS at minute 8 and recovered only to 10.8 FPS at minute 9.

The final minute's dedicated usage was 6,698 MiB, not a stable low-memory state. The minute-8 peak was 7,408 MiB, approximately 797 MiB above the 6,611 MiB DXGI budget at that sample. At minute 9, usage fell by 710 MiB, including a 555 MiB reduction in streamed textures and 66 MiB in title memory copies, but FPS only recovered from 7.4 to 10.8.

## Card-budget mechanism: active, but not a frame-rate fix

The runtime's card-memory summaries show that the 5,600 MiB policy caused substantial movement/reclamation:
- Target: 5,425 MiB; stream target: 5,320 MiB.
- At a later sample, 7,765 copies / 613 MiB had been moved; 10 items dropped; 137 had no room.
- At the final card-memory summary, 14,531 copies / 1,899 MiB had been moved; 33 dropped; 811 had no room.
- The final summary still reported `card_mb=7376`, `budget_mb=5600`, `over_budget_mb=1776`, 900/900 samples over target and at budget, and 43 queue waits.

This confirms that the policy is doing work but is not a hard cap. It also shifts a substantial amount of activity into PC memory and does not prevent title-demand geometry/streaming growth. The system's commit and shared GPU use rose during the run; the policy therefore has a host-memory and transfer cost.

## Important new evidence: hitch time is concentrated around Present

The runtime emitted many host hitch warnings. Representative records:
- `dt_ms=76.4, present_ms=48.8, prep_ms=8.6, gpu_wait_ms=0.0`
- `dt_ms=133.1, present_ms=61.8, prep_ms=5.2, gpu_wait_ms=0.0`
- `dt_ms=80.9, present_ms=75.2, prep_ms=2.8, gpu_wait_ms=0.0`
- `dt_ms=65.8, present_ms=60.8, prep_ms=2.1, gpu_wait_ms=0.0`
- `dt_ms=88.4, present_ms=80.8, prep_ms=4.1, gpu_wait_ms=0.0`

The scene-break samples reinforce the pattern:
- Scene break 1: 18.6 FPS before, 12.8 after; GPU wait 0.9 → 1.0 ms/frame.
- Scene break 2: 17.5 FPS before, 10.1 after; GPU wait 0.0 → 1.4 ms/frame.
- At minute 8, FPS was 7.4 while GPU wait was 1.2 ms/frame.

This does **not** prove that DXGI Present itself is the root cause. The runtime's `present_ms` can include driver/compositor/back-pressure effects, and a low measured GPU wait does not rule out GPU saturation or CPU/driver bottlenecks. But the logs now give a much stronger next target than simply reducing VRAM: isolate present blocking, frame pacing, queue back-pressure, and CPU-side submission/translation.

Other useful observations:
- Runtime logs report `LARP_SEND_AS_PREPARED=1` and a send-preparation diagnostic later in the run. This flag is not listed in the Patrick profile manifest, so future runs should record the complete effective environment or explicitly document inherited runtime flags.
- The title's adaptive settings log says FSR was active and texture detail was stepped down two levels. This is runtime adaptation, not evidence that the user manually changed settings. The visual profile should still be inspected in the supplied video; do not compare raw FPS without noting this adaptation.
- A host descriptor range of 1,000,000 views is reported. Uncapped descriptors were not enabled, so descriptor capacity remains a separate diagnostic.
- No device-removed event or panic was found in the supplied log.

## Revised diagnosis

Test 3 rejects the idea that a lower card budget alone will restore smooth outdoor performance. It does not reject VRAM pressure as a contributing factor: the card remains over the reported budget, the memory manager is moving copies, and geometry/streamed texture pools expand during the outdoor transition.

The strongest observed frame-time symptom is high `present_ms` during hitch events with comparatively low `gpu_wait_ms`. We should now measure the Windows presentation path and correlate it with runtime events before changing render settings or making an allocator patch.

## Next experiment: isolate presentation/frame-pacing behavior

Do not change the renderer, shadows, texture quality, resolution, FSR mode, or console target yet. Do not lower the card budget further. Keep the same route and full-shadow quality profile.

1. Return to the normal card-budget policy (`-CardBudget 0` / omit the option) and automatic stream budget. Test 4 is a baseline for presentation diagnostics, not another memory-pressure experiment.
2. Capture an OS-level PresentMon trace for the game process during the same indoor-to-outdoor route. Record the PresentMon version and capture command in the test notes. If PresentMon is not installed, stop and report that rather than installing an unverified build or substituting guessed command-line flags.
3. Keep the Patrick runtime log and profile manifest. Record whether the log shows `present_ms`, `prep_ms`, `gpu_wait_ms`, `thin_wait_ms`, `heapfeed_ms`, and queue/fence backlog around the same timestamps.
4. Capture Windows Task Manager / GPU engine and CPU utilization during the outdoor segment if practical. Record process CPU, GPU 3D/Copy utilization, dedicated/shared GPU memory, and system commit. These measurements help distinguish CPU submission, GPU execution, copy/eviction, and compositor/present back-pressure.
5. Compare frame-time percentiles and dropped/displayed presents, not only average FPS. A lower dedicated-memory number is not a success unless frame pacing improves and the image remains intact.

After Test 4, choose a narrowly scoped source-level investigation:
- If PresentMon shows long present/display latency or queueing while GPU execution is not saturated, inspect swapchain present mode, sync interval, frame latency waitable object, and driver/compositor interactions.
- If GPU execution is saturated, profile the graphics queue's expensive phases before touching memory management.
- If CPU frame preparation/submission is saturated, profile command recording, shader translation/cache misses, and heap-feed preparation.
- If copy/eviction activity correlates with hitches, inspect the residency and transfer path, including fence-safe lifetime and queue waits.

Do not change swapchain mode or disable synchronization blindly. Those changes can cause tearing, unstable pacing, or driver-specific regressions. Make one controlled change only after Test 4 identifies the relevant path.

## Branch scope and safety

This update records the supplied evidence and changes the next experiment. It does not modify the packaged Vodka executable or claim a renderer/allocator fix. The Patrick launcher currently embeds a precompiled upstream runtime; an actual GPU allocator or swapchain change requires patching and rebuilding the runtime itself, then validating it on the RX 5500 XT.

