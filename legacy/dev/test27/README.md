# Patrick 1.0.2 · Test 27

Test 27 asks whether Patrick can skip a full mesh compute dispatch for a live draw, whether pre-transform buffer data recurs on later drives, and whether the combined rendering and compute changes save time on RDNA1. The resolution remains native 1920 × 1080. See [Test 26 results](../../docs/development-log.md#test-26-driving-results) and [Test 27 implementation](../../docs/development-log.md#test-27-implementation).

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51974906303) · Native commit `8b4c1aa8b744` · [Verified package](build.json)

## Update

Close Patrick, the game and any earlier test menus. Leave the existing Test 24 through Test 26 folders in Local AppData. The launcher checks Test 26 first. If Test 26 used a shared cache, the last completed run can identify the active folder. For example, “Test 26 pipelines (shared storage in Test 24)” means those files remained in their original location. If neither matches, Patrick checks its current cache and then earlier compatible folders, newest first. The menu is a hint. Launch checks the game, shader inventory, adapter and driver. Future tests derive the previous test number from the build manifest. It continues to use an isolated copy of the Patrick launcher save.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test27.cmd
```

The header should show **TEST 27** and **8b4c1aa8b744**. If it finds an inventory, start with **2**. If the menu requests preparation or a repair, choose **1** once. No manual road or guardrail markers are needed.

## Collect the first result

1. Choose **2** for a Diagnostic drive. Keep OBS and other overlays closed. Drive to your usual start point.
2. Press **Ctrl+Shift+1** once at the checkpoint. Drive the familiar route for three minutes. **Ctrl+Shift+0** cancels the segment. The automatic eight-minute startup capture is separate.
3. Continue driving until the three low tones at the end of the five-minute diagnostic window. There is no separate RGP run. Exit normally and leave the launcher open until it creates the Desktop ZIP.
4. Check the console for **Vertex pipelines ready**, **Live vertex shader draws**, **Archive replays** and **Patrick Inputs**. Send the **T27 Diagnostic ZIP** first. If the game crashes, use **5** to recover partial evidence. If a road, object or shadow disappears, record the location and skip performance comparisons until the issue is understood.

## Check reuse and speed

Repeat **2** on the same route in a new game launch to test whether exact bytes survive across runs. Keep the cache. A second Diagnostic is useful for reuse evidence, even if the first drive already skipped commands. If there are zero ready vertex pipelines or missing input evidence, review the first ZIP before spending time on the rest.

For performance, run **3** (enabled) and **4** (control) without another discovery run in between. Use the same start point, route, camera and weather. Start one three-minute segment per game launch and wait for the two rising tones before exiting. Return both Clean ZIPs. Option **6** closes the menu.

Both Clean modes use the same generated layouts. Option 4 disables the direct vertex trial, local bank and associated command and table optimizations. The second ZIP includes `test27-local-comparison.csv` when the archive and build match and sufficient evidence is available. Positive **EstimatedSavedMs** means the enabled version was faster over matched windows. Traffic, batch breaks and other differences can affect the result. The Clean comparison measures the bundle of changes. Treat fewer than nine matched windows cautiously. The older reference in `test27-workload.csv` uses Test 25 Clean because only a Diagnostic drive was available for Test 26.

## Read the bypass numbers

| Field in `test27-bypass.csv` | Meaning |
|---|---|
| SessionVertexCandidates and SessionVertexReady | Pipeline construction attempts and accepted pipelines during the whole session, including startup. Check translation, interface and validation failures if ready is zero. |
| DirectVertexOffers and DirectVertexLimit | Draws reaching a compatible pipeline and the number held back by the 32-attempt limit per present. Failed binds fall back. |
| DirectVertexDispatchesBypassed | Nonempty single-group direct draws recorded as a graphics draw without issuing the mesh compute pass. The vertex shader calculates live triangles and positions. |
| DirectVertexMs and DirectVertexSpans | Cost per timed frame and completed GPU timing spans for the new graphics path, included once in raster time. Consecutive draws can share a span. Blank means unavailable. |
| ArchivedFullMeshDispatches | Full vertex and index data replayed under the existing complete-source checks. This can stay zero when the direct vertex path works. |
| SameBatchDirectDispatchesBypassed | Nonempty direct commands reusing a compatible earlier result in the same batch. |
| KnownNonemptyDispatchesBypassed | Sum of those three distinct categories during a valid manual segment. These are recorded commands. They do not establish GPU completion, time saved or world coverage. |
| SampledPCIndexCommands and SampledEmptyDispatchesSuppressed | Separate GPU observations of index-only reuse and empty commands. Neither counts toward the nonempty total. Missing or conflicting evidence can leave fields blank. |

A live vertex shader can repeat work for shared vertices. A real dispatch reduction can therefore coincide with slower rendering. Inspect the Clean result along with the counts.

## Input and compute evidence

- **`test27-input-status.csv`** reports the local input store. **Stored** means a new view, **Reused** means the first byte-for-byte match to a prior session, and **Repeat** means another match in this launch. Session totals include unpaired observations. **Guarded** and other failure statuses do not authorize reads or reuse.
- **`test27-inputs.csv`** joins observed source views to GPU samples by submission ID. **CrossEpochSameBodySets** and **CrossEpochChangedBodySets** compare repeated sets of observed inputs. An input can be a table, animation data or geometry. These are candidates for further study. No semantic classification of roads or automatic replacement of entire objects is assumed.
- **`test27-indirect.csv`** compares the original X count with the emitted dispatch for sampled grouped commands. A recent overlapping writer is a lead. The CPU binding report can still say **DispatchXUnknown** because it samples separately.
- **`test27-engine.csv`** reports indirect gates and identical table uploads reused. A gate may admit a nonempty dispatch. **`test27-hot-programs.csv`** lists measured program cost and input access constraints. **`test27-program-comparison.csv`** uses Test 26 Diagnostic as its timing reference.

The local byte store lives under the selected cache in `PatrickGeometry24\Input27-v1\records.bin`. Its limit is 64 MiB. Diagnostic reports include opaque IDs and measurements. The raw store stays on the PC. Share only the generated Desktop ZIPs.
