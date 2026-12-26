# Patrick 1.0.2 · Test 28

Can Patrick replace a mesh compute dispatch with a live vertex draw on the RX 5500 XT? [Test 27](../../docs/development-log.md#test-27-driving-results) failed at translation on all 171 attempts. Test 28 expands the translator, keeps the regular renderer as a fallback and records the stage reached by each candidate. Resolution stays at native 1920 × 1080.

[Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51982612850) · [Package checksums](build.json) · [Windows package checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51983808188) · [Implementation](../../docs/development-log.md#test-28-implementation)

## Update and check the cache

Close Patrick, the game and older test menus. Keep Patrick 1.0.1 installed. Leave the existing cache folders intact. The launcher uses an isolated copy of the Patrick save.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test28.cmd
```

Confirm **TEST 28** and **0901c62c272c**. Choose **1** once. Keep the console summary for the first report.

- The launcher prefers a compatible cache with both replay files and driver data, including shared storage. It checks the game and driver at launch. The menu shows a hint.
- Option 1 checks recorded shader containers with the current runtime and reuses matching keys. This pass reads only the local shader history. An unchanged, previously checked inventory can return directly to the menu. The first drive may still download the Test 28 package and compile new vertex variants. A missing or incompatible index, changed game or driver, or an incomplete repair can require a longer scan. A scan can reuse existing translations.
- Live shader history alone should no longer force a full rebuild. Patrick checks changed keys when the prior inventory is trustworthy. Its cache report and preload totals describe the last preparation of that shared store. A later drive can inherit those numbers.
- After a drive, check **Game startup** for real shader hits and misses. A pipeline progress bar also appears when loading cached data into the game.
- During preparation and Diagnostic runs, Patrick identifies old Test 26 shader and layout keys as it encounters their replacements. After verification it removes only superseded entries with the same payload and prints the space recovered. Untouched keys and unconfirmed replacements remain. Never delete the entire shared folder to reclaim old versions.

## First drive

1. Choose **2**. Keep OBS closed. Enter the game normally and drive to the usual checkpoint. Discovery is automatic.
2. Press **Ctrl+Shift+1** once. Drive the same route for three minutes. **Ctrl+Shift+0** cancels that segment. The first eight minutes of automatic capture are separate.
3. Let the manual benchmark finish and continue driving until the three low tones end the five-minute diagnostic window. Exit normally. Keep the launcher open until the Desktop ZIP is ready.
4. Share the **T28 Diagnostic ZIP** and the option 1 output. Leave the raw shader cache and private input data on the PC. If interrupted, choose **5** to recover what was recorded.

## Read the result

| Report | What to check |
|---|---|
| `test28-vertex.csv` | Session-wide creation attempts, ready pipelines, draw offers and recorded draws. Startup attempts count even if they precede the checkpoint. |
| `test28-reasons.csv` and `patrick-vertex28.txt` | Grouped and individual outcomes. Check `CompleteReasons` before treating the list as exhaustive. PixelCode identifies translated pixel code and can differ from a source shader identifier. |
| `test28-bypass.csv` | `DirectVertexDispatchesBypassed` counts draws issued without the usual mesh compute dispatch. `ArchivedFullMeshDispatches` counts stored geometry replays. `SameBatchDirectDispatchesBypassed` counts earlier results reused in a batch. Index-only reuse and suppressed empty commands earn no credit here. |
| `test28-render.csv` and the segment's `gpu-summary.csv` | Check local index bindings and the GPU timing spans for direct vertex draws separately. Vertex time is part of raster time. A recorded command alone cannot establish completed GPU work. |
| `test28-input-candidates.csv` and `test28-input-drives.csv` | Readable inputs that recur across drives, changes in the resulting geometry and gaps in the observations. The private byte store and comparison index stay in the selected cache. |
| `test28-table-reuse.csv` and `test28-engine.csv` | Secondary table hits, partial upload reuse and compute counters. A smaller upload does not establish how much GPU time was saved. |

A partial final interval can leave **170/180 seconds** of counters. The report labels this explicitly. A blank result means the evidence was insufficient. A ready pipeline can still have zero offers, fail binding or hit the trial limit of 32 attempts per native present.

## Decide whether to keep testing

If **Vertex pipelines ready** or **Live vertex shader draws** stays at zero, review the first ZIP before running comparisons. If geometry disappears or shadows break, note the location and camera angle. If draws succeed, repeat **2** in a separate game launch on the same route for cross-drive evidence.

Use **3** and **4** on matched routes to compare the combined changes. Both Clean modes keep native sizing and generated layouts. Option **4** disables the direct vertex trial, local geometry bank and associated gates together. Keep the save, route and camera similar. Compare mean and P99 frame times, then reverse the order if the result is close. A live vertex shader still computes current triangles and positions. New draws can cost more than the mesh work they replace.
