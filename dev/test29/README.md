# Patrick 1.0.2 · Test 29

This test asks whether Patrick can replace a single-group mesh compute dispatch with a live graphics draw on RDNA1 and restore the compact layouts missing from the [Test 28 drive](../../docs/development-log.md#test-28-driving-results). The profile stays at native 1920 × 1080. The driver still has to create pipeline objects in the game process.

[Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51989922270) · [Package checksums](build.json) · [Implementation](../../docs/development-log.md#test-29-implementation)

## Update and prepare

Close the game, Patrick and any earlier test menus. Keep Patrick 1.0.1 installed. Leave the existing cache folders in place. Patrick stages an isolated copy of the launcher save.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test29.cmd
```

Confirm **TEST 29** and **65e8f14f5c40**. Choose **1** once. Keep the console output for this first check.

- **Adopted** counts recorded shaders covered by a matching Test 28 preparation receipt. Patrick builds the first index without sending these to the translator.
- **Reused** counts shader IDs already indexed with the required variants. An unchanged verified history skips the selector and translator.
- **Queued** counts unique new shaders and shaders needing additional variants. When a recording grows, Patrick reads the old prefix sequentially to verify it before processing the appended records. A rewritten history requires reindexing. An untrusted or absent index and receipt can require a one-time preparation pass.
- The separate file inventory checks new or changed cache files. A missing required file, changed driver or incompatible game can trigger a longer repair. Patrick keeps old files until a replacement can be verified.

A new direct vertex program or a missing reader for a specific shader pairing can still require work at startup. Look at **Game startup** for shader misses and **Driver pipelines** for pipeline creation without a driver blob. These measure different work.

## First drive

1. Choose **2**. Leave OBS closed. Enter the game and reach the usual checkpoint. Discovery runs automatically.
2. Press **Ctrl+Shift+1** once. Drive the familiar three-minute route. **Ctrl+Shift+0** cancels the manual recording. The automatic opening capture is separate.
3. Continue until the manual segment and five-minute diagnostic window have both ended. Listen for the three low tones. Exit normally and leave the launcher open until the Desktop ZIP is ready.
4. Share the **T29 Diagnostic ZIP** and option 1 output. Leave the local shader and geometry banks on the PC. Option **5** recovers interrupted recordings.

Look for **Live vertex shader draws** and **Timed vertex draw spans** in the console. A positive draw count means Patrick recorded direct draws in place of mesh compute. Timed spans add evidence that the GPU executed that path. **Archive replays** measures reuse of complete stored geometry and may remain zero.

Review this diagnostic before running comparisons. If the direct path produces valid draws without visual corruption, repeat the route after a fresh launch. For a performance comparison, use **3** with local geometry enabled and **4** with the direct path, local bank and gates disabled. Both Clean drives retain the same layout policy. They measure the combined path. Traffic and weather can affect the result.

## Reading the evidence

| Report | What to look for |
|---|---|
| `test29-vertex.csv` and `test29-reasons.csv` | Session attempts, failures by stage and reason, pipelines ready, offers and actual recorded draws. |
| `test29-bypass.csv` | A positive `DirectVertexDispatchesBypassed` is recorded work that skipped mesh compute. Check `DirectVertexSpans` for timed GPU activity. A blank cell means evidence is unavailable. |
| `test29-render.csv` | Archived full geometry, index-only commands and validation errors are separate. Suppressing an empty dispatch does not count as a full bypass. |
| `test29-runtime.csv` and `patrick-assets29.txt` | Session totals for exact hits, repaired entries, repair failures, combined table reuse and blocked inputs. The detail file is created on demand. |
| `test29-assets.csv` and `test29-draws.csv` | Compare runtime layout matches and standard reader hits with actual mesh commands using generated layouts. |
| `test29-input-candidates.csv` and `test29-input-drives.csv` | Compare readable fragments separately from complete observations. Conflicts show when matching inputs still produce different outputs. Neither report enables geometry replay. |
| `test29-summary.csv` and `test29-program-comparison.csv` | Frame time, GPU timings and the prior Diagnostic reference. A recorded draw or an avoided upload alone cannot establish a speedup. |
