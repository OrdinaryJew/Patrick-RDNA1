# Patrick 1.0.2 Test 36

**Can Patrick save 10 ms per frame at native 1920 × 1080 without skipping effects?** Test 36 compares two modes in one runtime. Neither rotates modes, reuses stale lighting on purpose, or drops shadow draws to improve timing. The previous experiment produced intermittent green flashes on cars. Check those surfaces again.

[Driving evidence](../../docs/development-log.md#test-35-driving-results) · [Implementation and limits](../../docs/development-log.md#test-36-implementation) · [Target programs](targets.csv) · [Windows build identity](build.json)

## Run the test

Keep Patrick 1.0.1, your usual save, game files and SharedCache in place. Close older Patrick windows and OBS. Run in PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test36.cmd
```

| Option | When to use it |
|---|---|
| **1** | Prepare once. The first upgrade refreshes the compiler targets present in compatible history and new or changed records. Wait for the menu. A missing inventory, changed driver or damaged data may require repair. |
| **2** | Diagnostic drive with the candidate. GPU timings, sampled dispatches, geometry discovery and AMD sensors where available. Finish the three-minute segment, then wait for the three low tones at the end of the five-minute sensor window. |
| **3** | Clean drive with candidate compute and pixel translations, trimmed index ranges and eligible GPU-local index storage. Wait for the two rising tones. |
| **4** | Clean control drive with the original compiler path, full index ranges and the same shared geometry inventory. Wait for the two rising tones. |
| **5** | Recover an interrupted run. Partial data can explain a failure. It cannot establish a speedup. |
| **6** | Exit the menu. |

For each drive load the same save and start from the same checkpoint. Press **Ctrl+Shift+1 once** to start the 180-second manual segment. Follow the same route, camera and direction without pausing. **Ctrl+Shift+0** cancels. The separate automatic eight-minute recording includes startup and loading. Leave the hotkey alone during startup.

Exit the game normally after the tones. Leave the console open until each Desktop ZIP is ready. Repeat from the menu without clearing or preparing the cache between drives. Run **2, 3, 4** in that order. A second **2** on a fresh launch before the clean pair is useful for stored geometry when the first run has no prior records. Do not run another diagnostic between **3** and **4**.

Send the Desktop ZIPs and note approximate seconds after the hotkey for any flashing, missing objects or stalls. If a mode breaks the image, exit it and check the same scene with **4**. Keep private geometry, the save and shader data on the PC.

## Read the results

- **Frame time** comes from matching the two clean drives. The second eligible ZIP contains `test36-comparison.csv` and, when there are matches, `test36-pairs.csv`. Positive milliseconds mean the candidate was faster. `FullDriveDeltaMs` uses every frame, including unmatched traffic. `MeanSavedMs` weights the matched windows equally. The menu flags a 10 ms result only when both means reach the target with at least nine matches. Each pair is the same ten seconds of the route, within 10% of control mesh items per frame. Fewer than nine pairs out of 18 warrants a repeat. Even a full set cannot eliminate differences in traffic, time of day or scenery. Repeat in reverse order when a gain looks promising.
- **GPU cost** in `test36-costs.csv` uses accepted manual diagnostic windows, weighted by frame count. A program absent from one window contributes zero there. GPU spans include surrounding work. The 500 highest means cover general compute, ordinary draws, mesh pairs and selected support work. The pixel identifier on a mesh compute row describes its pair. Only draw and mesh raster rows refer to a pixel target. `test36-opportunity.csv` models hypothetical cuts to those costs. Do not add aggregate rows or treat the model as measured savings.
- **Compiler evidence** in `test36-kernel-health.csv` and `test36-kernel-details.csv` distinguishes selected variants and fallbacks. A selected variant may still have an identical body. A warm cache may have no new compiler events. File lengths alone cannot prove which version executed in a given draw.
- **Dispatch evidence** in `test36-dispatch.csv` counts sampled compute shader thread invocations on the direct queue. Zero can mean an empty command or a count gate. Sampling is biased toward targeted programs. The sample does not measure independent async work or prove a command is safe to remove.
- **Raster and geometry evidence** in `test36-raster-details.csv`, `test36-proof-details.csv` and `test36-proof-pairs.csv` separates command creation, sampled GPU counts, prior output matches and checks in a private depth target. These are different populations. No matched attribute or depth check authorizes a complete live mesh bypass.

The paired result covers the candidate as a whole. A single diagnostic cannot isolate savings from each feature. Missing or invalid data may leave a table empty or absent. Keep the raw ZIP even when a segment is unscored.
