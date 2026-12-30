# Patrick 1.0.2 · Test 54

**One Diagnostic drive compares both native drawing methods.** Keep the same vehicle camera and the usual route. No manual object selection or second drive is needed.

## Start the test

Close earlier Patrick windows and keep your existing installation, save and SharedCache. Run these commands in Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test54.cmd
~~~

Check that the menu shows **Test 54** and **`232d52267755`**. The game uses native 1920 × 1080 with full effects.

1. Select **1 · Prepare** once. This reuses compatible files and checks the cache for obsolete entries. Wait for the menu to return.
2. Select **2 · Diagnostic**. Load the usual save and use your usual vehicle camera. At the normal checkpoint press **Ctrl+Shift+1** once. Drive the familiar route for three minutes with the road in view.
3. Wait for recording to finish and for the three low sensor tones. Exit the game normally. Leave the launcher open until the Desktop ZIP is ready. Send the **T54 Diagnostic ZIP**. If anything flickered or disappeared, include its approximate time.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels a manual capture. Use **4 · Recover** if interrupted. Recovery can preserve evidence, but an incomplete run cannot establish a successful benchmark.

Option **3 · Clean** remains available for optional performance checks. It omits the paired offscreen drawing experiment and detailed GPU timing. Both modes retain the normal scene renderer. Their timing difference includes diagnostic work.

## What changes in this drive

Test 53 could check surface values only when a pixel belonged to one triangle. In the native crop, 59 of 80 nonempty draws had only overlapping triangles at the pixels with matching masks. Test 54 compares those layers individually.

For each large surface that reaches the native crop, a private worker draws the original reference and two versions of the stored model.

- **Packed** uses the Test 53 representation and vertex shader. This is the control.
- **Affine** recovers local XYZ from an earlier model only when the source projection supports a stable solution. The CPU projects a single anchor in double precision for each camera. The GPU positions each vertex relative to that anchor and reconstructs the three changing attributes. Invalid or missing models count as unavailable.

The worker matches triangles by their original index in the draw and which side faces the camera, regardless of the order in which fragments arrive. It compares depth and three interpolated values on each matched layer. More than eight layers or duplicate hits by one triangle mark the pixel as overflow. A crop with overflow cannot pass.

The comparison uses a 320 × 180 region centered near (960, 821) at native 1920 × 1080 pixel density. The game still shows the original scene. These private targets do not test final materials or occlusion by other objects. A surface in this region might be a road or a different object. No green replacement overlay is active.

## Reading the results

| Report | What to check |
|---|---|
| `test54-layers.csv` | Compare `FullMatches` and `AtProbe` for Packed and Affine. Check `Gained`, `Lost`, `Unavailable`, `MissingLayers` and `OverflowCrops` before drawing conclusions. |
| `test54-layers-models.csv` | Look for `RepeatedFull` and `RepeatedAtProbe`. These require at least two matching epochs for one model and no conflicts or missing evidence under the layer checks. |
| `test54-native.csv` | Test 53's single-triangle control. This retains its old meaning so the two experiments can be compared. |
| `test54-precision.csv` | CPU alternatives and the original GPU calculation. The new Affine GPU draw uses its own rounding and packing, so its result is measured separately. |
| `test54-direct.csv` and `test54-readiness.csv` | The separate checks for actual skipped work in the visible scene. The layer comparison grants zero skips. |

A **full match** requires nonempty coverage, matching fixed bytes, triangle sets and facing, depth within 0.00001 and every field on every matched layer within 0.00001 × max(1, absolute reference value). `WithVertexCheck` additionally requires the previous Packed vertex check. `CenterMatches` counts agreement at the probe alone. `AtProbe` requires the entire crop to pass too. A crop result cannot certify the entire object or establish saved frame time.

The additional buffers are private to the diagnostic worker. The new report records aggregate counts and errors. Vertex data and fragment values stay local.

[Windows manifest](build.json) · [Runtime changes](runtime.patch) · [Timing reference](reference.csv) · [Development log](../../docs/development-log.md#test-53-driving-results)
