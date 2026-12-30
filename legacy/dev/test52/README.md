# Patrick 1.0.2 · Test 52

**One Diagnostic drive is enough.** This test checks whether stored geometry can reproduce the original triangle coverage and changing surface fields on RDNA1. The experiment runs offscreen. No color overlay, road hotkey or second trip is needed.

## Start the test

Close earlier Patrick windows and keep your existing installation, save and SharedCache. Run these commands in Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test52.cmd
~~~

Check that the menu shows **Test 52** and **`9520333d9f58`**. The game uses native 1920 × 1080 with full effects.

1. Select **1 · Prepare** once. This reuses compatible files and checks the cache for obsolete entries. Wait for the menu to return.
2. Select **2 · Diagnostic**. Load the usual save and use your usual vehicle camera. At the normal checkpoint press **Ctrl+Shift+1** once. Drive the familiar route for three minutes with the road in view.
3. Wait for recording to finish and for the three low sensor tones. Exit the game normally. Leave the launcher open until the Desktop ZIP is ready. Send the **T52 Diagnostic ZIP**. If anything flickered or disappeared, include its approximate time.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels a manual capture. Use **4 · Recover** if interrupted. Recovery can preserve evidence, but an incomplete run cannot establish a successful benchmark.

Option **3 · Clean** remains available for optional performance checks. It omits the paired offscreen drawing experiment and detailed GPU timing. Both modes retain the normal scene renderer. Their timing difference includes diagnostic work.

## How the test works

[The last drive](../../docs/development-log.md#test-51-driving-results) identified a useful relationship between the three changing surface fields and the vertex position. For each stored vertex, Patrick calculates the difference between the earlier fields and the earlier clip-space X, Y and W coordinates. The device copy stores these three differences. A compute shader adds them to the newly projected coordinates before the original expansion executes. The saved model on disk stays unchanged.

After the original draw finishes, Patrick validates the draw identifier, model, vertex count and ordered triangle indices. For selected samples, a separate GPU worker uses native indexed draws to compare the generated positions against the original positions. Each view records a mask of triangle IDs and the maximum depth at each pixel. The overview uses 320 × 180. The second view is a **320 × 180 crop at native pixel density**, covering x = 800–1119 and y = 731–910. Its center is pixel (960, 821).

These draws test projected geometry. They omit scene occlusion, materials, lighting and the game's full rendering state. The depth check compares one maximum value per pixel and can miss a different overlapping surface at another depth. The GPU still executes the original expansion for the visible scene. No performance benefit is attributed to these draws.

## Read the evidence

Look for mesh family `f526` first. It includes large surfaces, and the road probe can also intersect other geometry.

| Report | What to check |
|---|---|
| `test52-device.csv` | Strict GPU matches. Every vertex must project, with exact attributes and consistent sampled coverage. |
| `test52-clipping.csv` | Independent CPU and GPU tests of partly projected triangles. A geometry match requires a nondegenerate visible polygon. |
| `test52-surface.csv` | `ExactDraws` requires matching attribute bytes. `WithinTolerance` permits the three changing fields to differ by at most 0.00001 × max(1, absolute reference value) on each vertex. All other fields stay exact. Both counts require motion and matching geometry. |
| `test52-raster.csv` | Missing and extra pixels, different primitive masks and maximum depth errors over 0.00001. Only completed pairs of views count. Empty views earn no match. |
| `test52-surface-models.csv` | Look for multiple epochs with no contradictory scored result. `RepeatedCrop` also needs at least two matching crop epochs and results for every queued sample of that model. Check unscored samples in `test52-device-models.csv`. |
| `test52-queue.csv` | Input capture outcomes joined to timestamped observations, including allocation pressure and missing inputs at the road probe. |
| `test52-bias.csv` and `test52-bias-methods.csv` | Separate errors in the position estimate from errors in the field formula. Calculations that use the observed live position are diagnostic only. |
| `test52-direct.csv` and `test52-readiness.csv` | Actual verified skips still require render receipts. Every new measurement above grants zero skips. |

`NativeProbeWithFields` counts nonempty matching native crops that include the center pixel and pass the field tolerance. `BothViewsWithFields` requires nonempty agreement in both views. Check `MissingPairs` and `UnscoredFields` before interpreting either. A queued draw may lack results after a worker failure or an interrupted capture. Raw mesh buffers, field values and pixel masks stay on the PC.

[Windows build manifest](build.json) · [Runtime changes](runtime.patch) · [Diagnostic timing reference](reference.csv)
