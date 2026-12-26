# Patrick 1.0.2 Test 31

**Question for this build** — Can Patrick replace mesh compute work without paying the savings back in interrupted batches? Test 30 issued 477,623 live direct draws during the clean comparison and recorded zero complete geometry replays. [See all four captures](../../docs/development-log.md#test-30-driving-results).

## Update and prepare

Use the existing Patrick 1.0.1 installation and save. Close the game, Patrick and older test menus. In PowerShell run the following commands.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test31.cmd
```

Choose **1** once. Wait for Patrick to return to the menu. Keep `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\SharedCache`. This build uses the same permanent inventory as Test 30. It can finish the earlier migration if needed. Existing pipeline history, compatible shader files, generated layouts and the geometry bank stay together. The new direct vertex shaders have their own version and can compile at first use. Changed game inputs, driver changes or a damaged inventory can require more preparation.

If option 1 reports a failed move, an ownership conflict or a missing inventory you expected to be there, preserve the folders and share the output. Deleting the cache would also remove the discovery history.

## Drive in this order

Close OBS and keep camera, route, direction, resolution and starting checkpoint consistent. Use a separate game launch for each row. Leave the menu open between launches.

| Option | Drive | What it measures |
|---|---|---|
| **2** | Diagnostic 1 | Collect direct draw scheduling, GPU timings, slot-1 observations, compute comparisons and automatic discoveries |
| **2** | Diagnostic 2 | Repeat the route after the first archive has been published to check recurrence and replay |
| **3** | Clean, direct vertices on | Measure frame time with the ordered direct renderer and shared geometry |
| **4** | Clean, direct vertices off | Repeat with the same shared geometry and generated layouts, using the emulated path for direct candidates |

1. At the checkpoint press **Ctrl+Shift+1** once and drive for three minutes. **Ctrl+Shift+0** cancels the marked segment. The automatic opening recording is separate.
2. For each diagnostic drive, keep playing until the five-minute sensor window ends with three low tones. No manual object marking is needed. Watch for road gaps, incorrect shadows, flicker, displaced triangles or stale objects.
3. Exit the game normally. Wait for the Desktop ZIP and the menu before starting the next drive. Patrick publishes valid discoveries during report generation. No additional preparation pass is needed between drives. **5** recovers available data from an interrupted session. **6** exits.
4. Share both **T31 Diagnostic** ZIPs, **T31 Clean** and **T31 Clean - Direct Off**, plus any visual observations. Include option 1 output if it repeats a long scan. Keep cache files and saved games on the PC.

## Interpret the reports

- **Frame time** — Compare mean, P99, frames over 100 ms and minimum VRAM headroom in the clean summaries. The 60 ms milestone is about 16.7 FPS. Sustained 30 FPS needs about 33.3 ms per frame. After both clean drives, look for `test31-direct-comparison.csv` in the second ZIP. Patrick matches the same ten-second positions within 10% estimated mesh demand. Positive estimated savings favor direct vertices. A single pair of drives can differ because traffic and camera motion changed.
- **Direct rendering** — `test31-scheduling.csv` reconciles queued, issued and immediate commands for the session. `test31-bypass.csv` separates live direct draws, same-batch reuse and complete archive replays within the marked segment. A draw still has vertex and raster work. Its measured duration does not tell us the time saved.
- **Geometry** — `test31-input-gates.csv` explains overlapping reasons a whole draw cannot be reused. `test31-gpu-inputs.csv` checks which observed input combinations agree or conflict with sampled output. IDs are local to one process. Repetition alone does not make geometry safe to reuse. Only `ArchivedFullMeshDispatches` counts complete archive replays.
- **Compute** — `test31-hot-programs.csv` compares visible inputs across adjacent frames for five programs. `test31-engine.csv` isolates complete upload placement reuse. `test31-program-comparison.csv` uses the second Test 30 diagnostic drive as the reference.
- **Control blocks** — A diagnostic segment may contain `test31-control-frames.csv` when a complete eight-frame holdout and both neighbors pass alignment and workload checks. A positive `ControlMinusNeighborsMs` means the off block was slower. Compare with the all-on differences before assuming a benefit. Missing comparisons mean insufficient evidence. Neither clean mode inserts holdouts.

See the [implementation notes](../../docs/development-log.md#test-31-implementation) and [build identity](build.json).
