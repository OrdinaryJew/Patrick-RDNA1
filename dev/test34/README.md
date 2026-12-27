# Patrick 1.0.2 Test 34

Do direct vertex draws actually save frame time on the RX 5500 XT? The two clean runs change only the direct routes. Both keep the Test 32 compute compiler, the revised upload cache, full pipeline replay and local geometry. The two diagnostic drives study pixel cost, compute inputs and repeated topology. See the [Test 33 results](../../docs/development-log.md#test-33-driving-results) and [implementation details](../../docs/development-log.md#test-34-implementation).

## Prepare

Keep the installed Patrick 1.0.1 launcher, the same game files and save, and the existing SharedCache. Close earlier menus, the game and OBS. Run these commands in PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test34.cmd
```

Choose **1** once. A healthy Test 33 inventory reuses the same shader and geometry formats, pipeline history and recorded-shader receipt. Leave the existing files in place. Missing or changed records, a driver update, a game update or damage can require preparation. The driver can still build a pipeline on first use. If an inventory unexpectedly disappears or repair fails, keep the output and folders intact.

## Four drives, three modes

Use the same save, route, checkpoint, direction and camera. Match the time of day where possible. Keep 1920 × 1080 native. Press **Ctrl+Shift+1** once at the checkpoint on every drive. The manual segment lasts three minutes. **Ctrl+Shift+0** cancels it. The automatic eight-minute startup capture is separate.

| Order | Menu | Purpose |
|---|---|---|
| 1 | **2** Diagnostic | Discover geometry inputs and collect GPU timing, raster and compute samples |
| 2 | **2** Diagnostic | Repeat to check discoveries across launches |
| 3 | **3** Clean, direct routes on | Time the ordered direct draws and selected indirect substitutions together |
| 4 | **4** Clean, direct routes off | Repeat using the normal emulated paths for those commands |

- On both diagnostic drives, finish the manual segment and wait for the three low tones ending the five-minute diagnostic window. Discovery is automatic.
- On the clean drives wait for the two rising tones. Keep the same cache and avoid changing the geometry inventory between them. No second preparation pass is needed.
- Exit normally after each drive. Leave the consoles open until the Desktop ZIP and menu return. Option **5** recovers an interrupted recording. Option **6** exits.
- Send all four Desktop ZIPs, including **Direct Off**. Mention traffic, detours, missing surfaces, stale shadows, misplaced triangles or a crash. If the image breaks, preserve that run and note the location. Keep game files and geometry banks on the PC.

## Read the results

Start with the clean manual segments. Test 33 averaged 89.71 ms with its new compiler pass and 88.82 ms with the earlier compiler. A 60 ms average would still require about 29 ms of savings per frame.

| File in the results ZIP | What to look for |
|---|---|
| `test34-summary.csv` | Complete manual segment at 1920 × 1080, average and P99 frame time, GPU busy percentage and minimum sampled VRAM margin |
| `test34-direct-comparison.csv` and `test34-direct-pairs.csv` | Look in the second clean ZIP. Positive EstimatedSavedMs favors direct routes on. Check the number of matched ten-second windows, median difference and which mode won more often. |
| `test34-batches.csv` and `test34-routes.csv` | Compare commands recorded with retired argument samples. Single-group substitutions, empty arguments and multi-group fallback have different costs. |
| `test34-raster.csv` and `test34-raster-health.csv` | Check query coverage and losses before interpreting per-route invocations and whole-pair GPU timing. Empty or clipped draws alone cannot justify skipping work. |
| `test34-upload-reuse.csv` and `test34-compute-targets.csv` | Look for verified descriptor matches and compare GPU time and sampled arguments for 20 programs. Reusing bytes does not eliminate the dispatch. |
| `test34-input-topology.csv`, `test34-input-blocks.csv` and `test34-replay.csv` | Compare input stability, index reuse and full replay separately. Repeated triangles can still need different vertex positions. |

The paired comparison requires complete captures with matching build, cache identity and geometry inventories. It checks direct and conditional command counts against the requested modes. Only the same time windows within 10% estimated mesh demand qualify. Traffic and scene changes still affect results. Missing data is inconclusive. [View the pinned candidate](build.json).
