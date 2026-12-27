# Patrick 1.0.2 Test 32

Test 32 asks whether the new compute compiler pass reduces driving frame time. It also tests whether indirect draws can avoid mesh emulation and whether Patrick can recover reusable geometry inputs from GPU buffers. See the [Test 31 measurements](../../docs/development-log.md#test-31-driving-results) and [implementation notes](../../docs/development-log.md#test-32-implementation).

## Prepare

Keep the installed Patrick 1.0.1 launcher, the same game files and save, and the existing SharedCache. Close earlier menus, the game and OBS. Run these commands in PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test32.cmd
```

Choose **1** once and wait for the menu. A healthy Test 31 inventory keeps compatible shaders, pipeline history, generated layouts and geometry discoveries in place. The first Test 32 check also considers three changed compute programs from recorded history. A missing entry, driver or game change, or a damaged receipt can require more work. The driver may compile new pipeline variants on first use. If an expected inventory disappears or a repair fails, keep the output and folders intact.

## Four drives, three modes

Use the same save, camera, time of day where possible, checkpoint and direction. Keep 1920 × 1080 native. Press **Ctrl+Shift+1** once at the checkpoint to start a three-minute segment. **Ctrl+Shift+0** cancels it. The automatic opening capture is separate.

| Order | Choice | Purpose |
|---|---|---|
| 1 | **2** Diagnostic | Discover geometry inputs and sample GPU costs and indirect arguments |
| 2 | **2** Diagnostic | Repeat the same route to check prior-launch matches |
| 3 | **3** Clean | Measure optimized compute with the new renderer |
| 4 | **4** Clean | Repeat with the previous compute code for the three target programs |

- Keep driving during diagnostics until the manual segment finishes and the five-minute sensor window ends with three low tones. Object discovery is automatic.
- In a clean drive wait for the two rising completion tones. Options 3 and 4 both keep local geometry, direct vertices and the new indirect path enabled. The comparison isolates the compute change. It cannot isolate the entire renderer.
- Exit the game normally after each drive and wait for the Desktop ZIP and menu. Keep the same cache between launches. No second preparation pass is needed. Option **5** recovers an interrupted recording. Option **6** exits.
- Share all four Desktop ZIPs, including **Base Compute**. Note route differences, heavy traffic, flickering, missing road surfaces, stale shadows, displaced triangles or crashes. If geometry visibly breaks, preserve the first diagnostic and stop the comparison. Both clean options use that renderer.

## Read the results

| File | Interpretation |
|---|---|
| `test32-summary.csv` | Manual frame times and FPS. Use the two clean drives as performance evidence. |
| `test32-compute-comparison.csv` | Appears when both clean reports meet the same-build, cache and archive checks. Positive EstimatedSavedMs favors optimized compute. Check the number of matched windows and repeat if traffic differs. |
| `test32-program-comparison.csv` | GPU timing versus the second Test 31 diagnostic. Traffic and profiling cost can vary. |
| `test32-masks.csv` | Compiler work observed during shader preparation. A warm hit can leave no fresh compiler evidence. |
| `test32-sample-health.csv` | Whether the GPU survey scheduled reads, declined inputs, reached its limits, or dropped observations. |
| `test32-samples.csv` | Which sampled inputs changed across adjacent epochs. An SRV is a read-only shader view. Large views are sampled in parts. Indirect dimensions describe the original source before any split or clamp. |
| `test32-batches.csv` | SingleGroupSamples counts retired samples where one group selected a direct draw and suppressed the emulated dispatch and indexed draw. ConditionalCommandsRecorded counts candidates only. Conflicts invalidate a performance conclusion. |
| `test32-bypass.csv` | Live vertex replacements, same-batch reuse and complete archived dispatches are counted separately. Avoid adding sampled results to command totals. |
| `test32-gpu-bank.csv` and `test32-input-gates.csv` | GPU input matches across launches, repeats this session and reasons inputs could not be captured. These reports cover the session. |
| `test32-render.csv` | Resident local index pages and complete archived mesh replays. A local index hit can still require mesh work. |

A diagnostic can include `test32-control-frames.csv` when the surrounding frames and counters align. Both direct routes are disabled together for short diagnostic intervals. Compare with the all-on timing variation before attributing a change to the renderer. Neither clean option inserts these intervals.

Some files require specific evidence. A missing report is inconclusive. Keep the private geometry banks and shader caches on the test PC. [View the pinned build](build.json).
