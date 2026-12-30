# Patrick 1.0.2 · Test 53

**Run one Diagnostic drive.** The question is whether a native indexed draw can reproduce a saved surface as the camera moves. The original scene remains visible throughout. No green overlay or second run is needed.

## Start the test

Close earlier Patrick windows and keep your existing installation, save and SharedCache. Run these commands in Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test53.cmd
~~~

Check that the menu shows **Test 53** and **`6e3b956c7a7a`**. The game uses native 1920 × 1080 with full effects.

1. Select **1 · Prepare** once. This reuses compatible files and checks the cache for obsolete entries. Wait for the menu to return.
2. Select **2 · Diagnostic**. Load the usual save and use your usual vehicle camera. At the normal checkpoint press **Ctrl+Shift+1** once. Drive the familiar route for three minutes with the road in view.
3. Wait for recording to finish and for the three low sensor tones. Exit the game normally. Leave the launcher open until the Desktop ZIP is ready. Send the **T53 Diagnostic ZIP**. If anything flickered or disappeared, include its approximate time.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels a manual capture. Use **4 · Recover** if interrupted. Recovery can preserve evidence, but an incomplete run cannot establish a successful benchmark.

Option **3 · Clean** remains available for optional performance checks. It omits the paired offscreen drawing experiment and detailed GPU timing. Both modes retain the normal scene renderer. Their timing difference includes diagnostic work.

## How the test works

[The last drive](../../docs/development-log.md#test-51-driving-results) identified a useful relationship between the three changing surface fields and the vertex position. For each stored vertex, Patrick calculates the difference between the earlier fields and the earlier clip-space X, Y and W coordinates. The device copy stores these three differences. A compute shader adds them to the newly projected coordinates before the original expansion executes. The saved model on disk stays unchanged.

After the original draw finishes, Patrick validates the draw identifier, model, vertex count and ordered triangle indices. For selected samples, a separate GPU worker uses native indexed draws to compare the generated positions against the original positions. Each view records a mask of triangle IDs and the maximum depth at each pixel. The overview uses 320 × 180. The second view is a **320 × 180 crop at native pixel density**, covering x = 800–1119 and y = 731–910. Its center is pixel (960, 821).

These draws test projected geometry. They omit scene occlusion, materials, lighting and the game's full rendering state. The depth check compares one maximum value per pixel and can miss a different overlapping surface at another depth. The GPU still executes the original expansion for the visible scene. No performance benefit is attributed to these draws.

## What the comparison draws

The generated draw uses a persistent vertex buffer and 16-bit indices built from prior models. A native vertex shader projects each vertex using the current object and camera data. The separate reference draw uses the recorded output of the original expansion. Both draw on private targets after the original work finishes. The generated draw never reads the live vertex stream.

Each trial produces a 320 × 180 overview and a 320 × 180 crop at native pixel density centered around (960, 821). Patrick compares pixel coverage, the triangles touching each pixel and their maximum depth before scene occlusion. For the large-surface pair `f526/61d4`, it also checks three perspective-interpolated values at each pixel with one matching triangle. Overlapping triangles can write different values at the same pixel, so those pixels are counted separately.

## Read the evidence

| Report | What matters |
|---|---|
| `test53-native.csv` | Start with the `f526` row for `NativeCrop`. `FullMatches` requires a nonempty view with matching geometry, vertex checks, all three interpolated fields within tolerance and zero overlaps. `PartialMatches` allows unchecked overlapping pixels. `StressPairs` includes trials that failed the initial geometry check. Those never earn field matches. |
| `test53-native-models.csv` | `RepeatedFullCrop` requires full matches in at least two distinct epochs, no contradictory observations and complete evidence for the model. Check `BothViewsChecked` for agreement in both views on the same draw. |
| `test53-precision.csv` | Compares four fixed CPU calculations with the GPU control across whole draws. Look at `Gained`, `Lost` and `GpuPassUnavailable` together. `StillMissWithLive` isolates field errors that persist even when given the observed coordinates. This substitution is diagnostic only. |
| `test53-surface.csv`, `test53-raster.csv` and `test53-queue.csv` | Vertex checks, per-view mask and depth differences, and missing input samples. The queue now includes harder cases. Compare like populations across tests. |
| `test53-readiness.csv` and `test53-direct.csv` | These track actual skipped work. The new offscreen tests cannot authorize a skip or measure frame-time savings. |

The three field values use a tolerance of 0.00001 × max(1, absolute reference value). Other attribute bytes must match exactly. Empty views earn no matches. A matching crop alone cannot establish that the object is a road, that its material shades correctly, or that it passes scene depth and stencil. The new logs contain counts and error summaries. Raw mesh buffers, field values and pixel masks stay local.

[Windows manifest](build.json) · [Runtime changes](runtime.patch) · [Test 52 timing reference](reference.csv) · [Development log](../../docs/development-log.md#test-52-driving-results)
