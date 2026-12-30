# Patrick 1.0.2 · Test 57

**Run one Diagnostic drive.** The two indirect mesh families from Test 56 now get a per-triangle comparison at 1920 × 1080 pixel centers. The original game draw stays active. Keep your installation, usual save, full effects and SharedCache.

## Run on Windows

Close earlier Patrick sessions. In PowerShell run

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test57.cmd
~~~

Check the menu for **Test 57** and native build **`2459ba99b9c3`**.

1. Select **1 · Prepare** once and wait for the menu. Leave all caches in place.
2. Select **2 · Diagnostic**. Load the usual save and use the usual vehicle camera. The opening eight minutes record automatically. At your checkpoint, press **Ctrl+Shift+1** once. Drive the normal route with the road in view for three minutes.
3. Wait for the three low tones and exit the game normally. Leave the launcher open while it creates the Desktop ZIP. Share the **T57 Diagnostic ZIP** and the approximate time of any visible problems.

Skip **3 · Clean** for this test. Use **4 · Recover** for an interrupted run. **Ctrl+Shift+0** cancels the manual recording.

## What changed

In [Test 56](../../docs/development-log.md#test-56-driving-results), one model matched the vertex and index checks 40 times without touching the coarse grid. A different model matched twice with just two grid hits each time. Every linked prediction retained an input warning. Test 57 tests these observations separately.

- **Before mesh expansion**, Patrick chooses a stored model using the original lookup and records whether the render pass and root constants match its seed. The GPU projects the model into private storage using current inputs. The existing renderer still expands the original mesh.
- **After the GPU finishes**, a worker compares both streams at pixel centers, triangle by triangle. It measures lost and added samples, facing, depth and perspective interpolation of the stored fields. No other triangle can cover up a disagreement. Empty observations earn no credit. Invalid projections, unknown fields and work over the per-draw limit stay separate.
- **For input warnings**, the report checks which shader and resource conditions were present. It compares the object bytes captured by two independent paths and tests whether accounting for changes in orientation explains failed position predictions. These checks use retired data and cannot decide to skip expansion.

## Read the results

| Report in the ZIP | What to look for |
|---|---|
| `test57-anchor-models.csv` | Look for a model chosen before expansion with matching indices, vertex fields and moving geometry in multiple epochs. Model numbers are local to one launch. |
| `test57-footprint-models.csv` | `Compared` counts observations with covered samples on either side. `GridPassFailed` flags errors missed by the coarse check. `RepeatedCoverage` requires matches in at least two distinct epochs with no measured contradiction or missing required comparison. |
| `test57-input-models.csv` | Check `FilterMiss`, `FilterConflict` and `ExcludedFull` for failures admitted or good matches excluded by the new filter. Compare `BothObjectCopies`, `ObjectMismatch`, `MissingSlot`, `PairRisk` and the two pose trials. |
| `test57-footprint.csv` and `test57-input-audit.csv` | Totals by shader pair for each marked drive. Use the per-model reports to confirm that the same candidate passed. |
| `test57-gates.csv` and `test57-static-evidence.csv` | Read live stored skips separately from cached indices with live attributes and direct vertex commands. |

`RepeatedWithFilter` requires a repeated covered model and two distinct matching epochs that also passed the new pass and constants check. Inspect `InputRisk` and `BothCopiesMatch` separately. The comparison assumes smooth float interpolation before occlusion. It does not execute the material shader, identify a road, establish all input lifetimes or measure time saved. The older large-surface experiment remains a separate offscreen control.
