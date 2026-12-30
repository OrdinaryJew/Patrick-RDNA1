# Patrick 1.0.2 · Test 56

**Run one Diagnostic drive.** Patrick tests whether a stored mesh can be reconstructed before the original GPU work begins. This build keeps native 1920 × 1080, full effects, the existing save and the permanent SharedCache.

## Run the test

Close previous Patrick sessions. Keep your shader, driver and geometry caches. In Windows PowerShell run

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test56.cmd
~~~

Check for **Test 56** and native build **`cdcd7574019f`**.

1. Choose **1 · Prepare** once. Wait for the menu. Leave the cache in place so Patrick can reuse compatible entries.
2. Choose **2 · Diagnostic**. Load your usual save and use the usual vehicle camera. The first eight minutes record automatically. At your normal checkpoint press **Ctrl+Shift+1** once and drive your normal route for three minutes with the road in view. Discovery runs automatically.
3. Wait for the three low sensor tones. Exit the game normally. Leave the launcher open until the ZIP appears on the Desktop. Return the **T56 Diagnostic ZIP** and the approximate time of any flicker, missing surface or stall.

**3 · Clean** is optional. Skip it for this experiment. **4 · Recover** collects an interrupted run. **Ctrl+Shift+0** cancels the manual recording.

## What a match means

### A model selected before expansion

[The previous diagnostic](../../docs/development-log.md#test-55-driving-results) identified two families with repeatable inputs and promising motion predictions. The earlier predictor required vertices from the current output. Test 56 tests whether an earlier model and the current object and camera inputs are sufficient.

- On an eligible indirect draw that produces a single mesh group, Patrick records a compact local vertex and index buffer in process memory. A pair of complete CPU snapshots identifies a possible repeat. A changed shape, pass or material disqualifies that key. A new launch starts a fresh experiment.
- On a later draw, Patrick fixes the model choice while recording the command list. A private GPU dispatch uses that prior buffer and the current input snapshots before the ordinary mesh expansion. The original game path runs unchanged. A ticket links the private output to its command, model and vertex count.
- After completion, Patrick checks the indices, attributes, projected vertices, clipping, winding and sampled depth. It also evaluates two CPU transforms to distinguish a pose problem from a packed GPU precision problem. The new model bank has a limit of 256 immutable slots. Previously validated SharedCache content remains available separately.

| Diagnostic field | Interpretation |
|---|---|
| Learned | A usable earlier sample was stored in this process. |
| Preselected and Linked | A model was chosen in advance and the report could verify the original observation. |
| CpuPass and AffinePass | Earlier vertices and current inputs predicted the moving geometry on the CPU. |
| Stamp | The GPU result carried the expected command, model and vertex count. |
| Full and Exact | Full requires a moving match within all limits, including a quarter pixel and 0.00001 normalized depth. Exact also requires bit-identical vertex positions. |
| FullWithHits | A full match covered at least one sampled screen point before scene occlusion. |
| RepeatedCoveredModels | A model produced qualifying results with coverage on at least two distinct epochs. |
| OtherRisk | Other inputs may still affect the original shader. A successful prediction alone cannot clear this risk. |

The ZIP includes `test56-anchor.csv` and `test56-anchor-models.csv` when the required evidence is available. A missing report means the experiment could not be verified. Keep the raw ZIP for diagnosis.

### Camera depth and surface interpolation

A second experiment redraws an occupied 320 × 180 crop at native pixel density. It checks up to eight layers per pixel, repeats the original reference, and compares three live controls with three generated alternatives. The new methods test both conventions for pixel depth scaling, transmit projected X, Y and W separately, or reconstruct X and Y from the pixel center and an explicit W. The generated methods use their own stored data. Live controls receive no generated credit.

Read `test56-perspective.csv` and `test56-perspective-models.csv` alongside the earlier layer and control reports. Compare `ComparableNear` and `ComparableNearW` on the common set of matching geometry. `GeneratedFull` counts complete crop matches under each method. A repeated match is still private evidence.

### What remains

Neither experiment identifies a road by appearance, suppresses the original dispatch or measures recovered frame time. Green highlighting stays off. The two indirect families together averaged about 0.008 ms of expansion per frame in Test 55. They test the reconstruction method. Applying it to more expensive draws still requires complete input verification, correct surface output and proof that the replacement can safely take over the original work.

[Windows build manifest](build.json) · [Runtime changes](runtime.patch) · [Development log](../../docs/development-log.md#test-56-implementation)
