# Patrick 1.0.2 · Test 42

**Can Patrick skip the original mesh expansion by selecting a stored vertex and index buffer before the draw?** Compare two clean drives with the same indexing and compute settings. The diagnostic checks what the GPU drew. The clean comparison checks whether the change helped the frame.

[Test 41 results](../../docs/development-log.md#test-41-driving-results) · [Native changes](runtime.patch) · [Build identity](build.json) · [Menu](../../Patrick-Test42.cmd)

## Run four drives

Keep the existing Patrick 1.0.1 installation, save, game, driver and SharedCache. Close Patrick and recording software, then run in Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test42.cmd
~~~

Check for **Test 42** and build **`35a473b59323`**. Choose **1 → 2 → 2 → 3 → 4**. Each drive starts in a fresh process. Keep the camera, checkpoint, route and direction as similar as possible.

| Option | Action | Why it matters |
|---|---|---|
| 1 | Prepare once. Wait for the cleanup totals and return to the menu. | Patrick reuses compatible shader entries, recorded pipelines and local discoveries. It checks new and changed entries and retires confirmed obsolete files. |
| 2 | Start the first diagnostic. Drive along one ordinary road with a safe turning point and return along it. | Learn which surfaces recur, what inputs change and which draws can use private buffers. |
| 2 | Restart and repeat that three-minute drive. | Exercise the new probe list and look for reuse across launches. A matching row already on the GPU may also qualify during a diagnostic. |
| 3 | Run the same drive with early stored substitution enabled. | Measure the candidate with the latest bank. A row first uploaded on this launch can qualify even if neither diagnostic displayed a highlight. |
| 4 | Immediately repeat with early stored substitution disabled. | Keep shared indexing, later matches, input pages, compute and quality settings enabled. |
| 5 | Recover a report after an interrupted launch. | Keep partial evidence and repeat incomplete clean drives. |
| 6 | Exit. | Keep the cache for the next test. |

In **every drive**, press **Ctrl+Shift+1** once at the same checkpoint. This starts the three-minute manual measurement. **Ctrl+Shift+0** cancels it. Startup also records automatically for up to eight minutes. Continue through the end tones, exit the game normally and leave PowerShell open until it prints the Desktop ZIP path. Each clean drive needs exactly one complete manual capture. Avoid preparing shaders, changing the save or running another diagnostic between options 3 and 4.

Send the two diagnostic ZIPs and both clean ZIPs. Include approximate times for any missing surfaces, seams, flashing, shadows, stalls or sudden camera changes. No object-marking hotkey is required. Keep private archives on this PC.

## Read the evidence

| Report | What it establishes |
|---|---|
| `test42-static-evidence.csv` | With valid receipts, **FullStored** counts sampled commands with a matching early selection, gate and bank draw. **IndexedWithLiveAttributes** still performs live vertex work. A late full match by itself saves no expansion. |
| `test42-outcomes.csv` and `test42-visibility.csv` | The counts separate offers made from prior proof and proof learned on the drive. Sampled indirect commands have their own depth and timestamp results. A passed sample can belong to an offscreen pass. Draw duration measures the replacement draw itself. |
| `test42-surface-events.csv`, `test42-surface-probes.csv` and `test42-lineage.csv` | Recurring projected shapes, changes to attributes, camera motion, input coverage and conflicts. The next diagnostic can follow up to 24 ranked shader pairs. Shared shader names alone cannot identify a road. |
| `test42-compute-focus.csv`, `test42-compute-links.csv` and `test42-compute-sites.csv` | Compute cost per program and queue, argument writers, data readers, overwrites and unresolved resources. Several draws can share one producer. Count its time once. |
| `test42-prewarm.csv` | Pipeline builds and waits during the manual measurement, including the key behind the long Test 41 control hitch. A first-use pipeline can still stall. |
| `test42-comparison.csv` and `test42-pairs.csv` | Positive differences favor the candidate. Check **ComparisonReady**, matched window count, **MatchedStoredSkips**, mean, median and P99. Without confirmed stored work in comparable windows the drive difference is descriptive only. |

When the diagnostic finds an unambiguous, timed, depth-passing stored draw and can validate the local record, it prints a path to **`PatrickGeometry24\patrick-highlight42.png`** in the active SharedCache folder. Green shows the projected triangles before occlusion. The preview stays on the PC. Only a newly printed path and matching timestamp indicate a new image. A previous preview can remain if a later drive has no eligible draw. The preview cannot establish final screen coverage or which object a player recognized.

Clean comparison requires compatible cache and bank identities, identical observed compute selections, verified native 1920 × 1080 sizing, warm runs and at least nine of eighteen 10-second intervals within 10% of the control mesh workload. An early stored draw in those windows is required to attribute a timing difference to this experiment. Repeat promising results in reverse order to check traffic, cache and route effects.

## What option 1 can remove

The additional scan runs after successful preparation, including an unchanged inventory. It checks ownership and active cache selection under the launch lock. It removes completed temporary files with a published replacement, obsolete verified comparison indexes, superseded replay receipts and incomplete pipeline blobs. A separate check requires proof of a different, superseded driver and valid replay histories before removing that generation's recognized driver binaries. Shader and layout retirement requires independent native proof of replacement.

The report shows files checked, removals, logical MiB and deferrals. Shared links can make the physical space recovered smaller. Unknown files, useful discoveries, current pipeline history, active or locked files and uncertain replacements stay in place. Do not delete SharedCache. If maintenance is deferred, retry option 1 once other Patrick processes are closed.
