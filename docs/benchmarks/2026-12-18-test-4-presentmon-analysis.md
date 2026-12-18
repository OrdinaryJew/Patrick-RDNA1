# Test 4 — PresentMon capture (2026-12-18)

## Result

Test 4 completed successfully. The profile manifest records exit code 0 and confirms the RX 5500 XT, Ryzen 5 3600, Series S console selection in the runtime, automatic stream/card budgets, and full-shadow setting (`ShadowMode=0`). The runtime binary is still the pinned Vodka Legacy v0.8.8 executable (SHA-256 `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`).

The user reported that the run looked substantially better subjectively. That observation is useful, but the capture does not show a consistently high frame rate; interpret the visual impression separately from the measured capture.

## PresentMon data

- Captured process: `vodka.exe` (PID 7411); 7,411 frame rows.
- Capture interval for the game process: approximately 7 minutes 36 seconds.
- Average frame time: 61.49 ms (about 16.26 FPS).
- Median frame time: 62.08 ms.
- Frame-time p90 / p95 / p99: 87.80 / 95.26 / 117.92 ms.
- 7,406 / 7,411 frames used Hardware: Independent Flip; 4 were Composed: Flip and 1 Hardware Composed: Independent Flip.
- Sync interval was 0 for all game rows; tearing was allowed for 7,405 rows.
- Median GPU busy: 61.29 ms; median GPU time: 61.99 ms; median GPU wait: 0.56 ms.
- Median CPU busy: 11.48 ms; median CPU wait: 53.08 ms.
- Median display latency: 64.76 ms; median displayed time: 62.51 ms.

The combination of high GPU busy time and low median GPU wait makes GPU execution/load a stronger candidate than a simple present-queue wait explanation. Low GPU wait does not mean the GPU is idle. PresentMon data alone cannot identify which rendering pass or shader workload is responsible, and the long CPU wait may partly reflect the application's pacing around GPU work.

## Runtime log observations

- The launcher log includes a PowerShell `RemoteException` / `NativeCommandError` report while capturing native-process output, but the profile manifest records `ExitCode=0`, and the runtime initializes successfully. Treat this as output-stream handling, not evidence of a runtime launch failure.
- The log contains repeated frame-hitch warnings near the end of the session, including samples with `present_ms` around 56–66 ms, `prep_ms` around 2–7 ms, and mostly low `gpu_wait_ms`. The final messages show the title window closing and the runtime ending.
- The profile manifest confirms automatic budgets; no explicit card or stream budget was supplied.
- The runtime reports Xbox Series S as the selected console. The “Series X 1.0.2.1” string is the upstream build label, not the selected profile.

## Interpretation and limitations

This is the first OS-level PresentMon capture in this test series. It provides useful frame/display/GPU timing, but it is not a directly controlled A/B comparison against Tests 1–3 because those runs did not have the same PresentMon capture instrumentation. The CSV also spans the game session and includes a small number of other processes; all calculations above are filtered to `vodka.exe`.

The user’s report of better-looking gameplay should be retained as qualitative feedback, not converted into a measured FPS claim. The PresentMon capture's aggregate is approximately 16.3 FPS, with substantial frame-time variation and long-tail hitches.

## Next investigation

1. Preserve the current visual settings, Series S profile, and automatic budgets.
2. Establish a repeatable in-game segment and collect a second PresentMon capture with the same route and duration, ensuring the measurement window excludes menus/loading and the post-game window-close period.
3. Correlate PresentMon GPU busy/GPU time against the runtime's per-frame phase timings and memory/session-watch telemetry for the exact same interval.
4. If GPU execution remains dominant, profile the expensive rendering passes/shader workload on RDNA1 before changing swapchain or memory policy.
5. Do not lower texture/shadow/lighting quality or claim a renderer/allocator fix based on this test.

## Artifacts

- User-provided `Patrick-Test-4-PresentMon.csv`
- User-provided `larp-20261218-003219.log`
- User-provided `patrick-rdna1-profile-20261218-003217.txt`
- User-provided gameplay video `2026-12-18 00-33-40.mp4`

No runtime source code or packaged executable was changed by Test 4.
