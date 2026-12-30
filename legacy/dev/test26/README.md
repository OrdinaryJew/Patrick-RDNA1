# Patrick 1.0.2 · Test 26

Test 26 measures three ways to reduce mesh work at native 1920 × 1080 on RDNA1. Patrick can bind a verified local index buffer, suppress an empty indirect command, or reuse an entire output under stricter conditions. Each has a separate counter. See the [Test 25 results](../../docs/development-log.md#test-25-driving-results) for the hardware baseline.

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51968979709) · Native build `3c63afe7cd8b` · [Package checksums](build.json)

## Update and run

Close the old test menu and game. Keep the Test 24 and Test 25 folders in Local AppData. The new Windows package and reports are separate. Patrick uses the existing cache in place when the game, graphics adapter, driver and shader inventory match.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test26.cmd
```

The menu shows **PC index bank**. Select **2** if you already prepared a compatible cache. Use **1** if the menu requests preparation, you changed the game or driver, or a repair is needed. A second preparation pass is unnecessary. Patrick uses the launcher save through an isolated copy.

| Option | Purpose |
|---|---|
| 1 | Verify or prepare shaders and apply pending discoveries |
| 2 | Diagnostic drive with automatic discovery, GPU timing, count checks and optional AMD sensors |
| 3 | Clean drive with local geometry and command gating enabled |
| 4 | Clean control with local geometry and command gating disabled. Keep the same layouts and live width selection |
| 5 | Recover an interrupted capture |
| 6 | Exit |

### First drive

1. Select **2**. Keep OBS and overlays closed. Use your usual save and checkpoint.
2. Press **Ctrl+Shift+1** once when ready to drive. Follow the same route for three minutes. **Ctrl+Shift+0** cancels. No object markers are needed.
3. Let the three-minute segment and five-minute telemetry window finish. Listen for the three low tones. The automatic eight-minute startup recording is separate.
4. Exit the game normally and leave the launcher open while it processes discoveries and creates the Desktop ZIP. Return this Diagnostic ZIP first. If you see corruption, report where it appeared.

### Performance comparison

Run **3**, then **4** on the same route with the same checkpoint, camera, weather and traffic as closely matched as possible. Use one three-minute capture per launch. Avoid additional discovery or cache changes between the two drives. Return both ZIPs. Clean captures omit readback, so sample fields should be blank. The second Clean ZIP contains the comparison when the runtime, cache and archive identities agree and enough workload windows match. A positive **EstimatedSavedMs** means the enabled drive was faster. The comparison includes lookup costs, command gating, table reuse and normal traffic variation. It cannot isolate the cost of an individual optimization.

## What the numbers mean

| Report | Interpretation |
|---|---|
| `test26-bypass.csv` | **ArchivedFullMeshDispatches** counts verified-key replays of cached vertex and index data. **SameBatchDirectDispatchesBypassed** counts nonempty direct work sharing a prior result in the same batch. **KnownNonemptyDispatchesBypassed** adds those two. Indirect duplicates remain separate because their live size is unknown to the recorder. |
| `test26-bypass.csv` | **SampledEmptyDispatchesSuppressed** counts sampled zero-group commands after checking the GPU count word against the compact header and draw arguments. These commands already had no vertex work. **CountGatedMeshCommands** includes positive counts that continued normally. |
| `test26-render.csv` | **SampledLocalIndexCommands** counts sampled commands whose PC buffer address, index format, draw arguments and indices passed validation. The renderer still computes live vertices for these. **SampledBeyondTop2** in the bypass report shows use beyond the old two-row limit. |
| `test26-capacity.csv`, `test26-reuse.csv` | Compare the pre-drive archive with the recorded layouts. Look at **IndirectSingle**, **LookupReachable** and **ReachableObservedMatches**. Ranking is simulated for eligible layouts, and the GPU selects the actual path. The recording covers the first group of a sampled draw. |
| `test26-fields.csv` | Compare the first 90 seconds with the last 90. **SameAttributesNewPosition** flags matching referenced attributes with changing position. **SameLiveBody** covers the sampled active fields. A repeated digest cannot identify an object or authorize replay. |
| `test26-bindings.csv`, `test26-writers.csv`, `test26-compute.csv` | Shader inputs, candidate GPU producers and whole-program timing. Overlapping resource ranges require further validation. |
| `test26-local-comparison.csv`, `test26-local-pairs.csv` | Matched ten-second windows from the two Clean drives. |

Patrick can load up to 32,768 local R16 patterns. Each holds 384 indices. A bounded GPU lookup suggests a candidate. The shader verifies the layout and every live or culled triangle index before binding a PC row. Any mismatch retains live expansion. The lookup covers the grouped single-meshlet indirect path. Direct and multi-group work have different constraints. Older two-row specializations can still operate on fallback paths.

Full static replay still requires a complete, consistent source key. The new shared-output path can skip a second command only in the same compatible batch under matching pipeline, input, dispatch and output conditions. A drive can produce many PC index commands and zero full replays. Neither index matches nor command counts establish map coverage or a frame time saving. The private geometry, PC buffers and comparison history stay on the test machine.
