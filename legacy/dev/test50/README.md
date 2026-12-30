# Patrick 1.0.2 · Test 50

**Can Patrick rebuild the full vertex data of a moving view from a previous launch?** The [Test 49 drives](../../docs/development-log.md#test-49-driving-results) showed repeatable positions on some meshes. Surface candidates still had three changing fields. Test 50 builds a PC vertex stream and 16-bit triangle indices in memory, then checks them against the real draw.

The new comparison runs on the CPU when GPU readback is ready. It builds the candidate before reading the reference output. The original GPU expansion and rasterization still run. You should see the normal game with no highlighting.

## Run two drives

Keep the existing install, save, shader cache and SharedCache. Close other Patrick windows and recording software. In Windows PowerShell run the following commands.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test50.cmd
~~~

Check that the menu says **Test 50** and **`068934db6e8a`**. Both profiles use native 1920 × 1080 and the same graphics settings.

1. Select **1 · Prepare** once. Wait for cache preparation and cleanup to finish.
2. Select **2 · Diagnostic**. Start from your usual save. Press **Ctrl+Shift+1** once at the usual checkpoint. Drive your normal route for three minutes, keeping the usual camera. Wait for the end of recording and the three low sensor tones. Exit normally and leave Patrick open until the Desktop ZIP is ready.
3. Go straight to **3 · Clean** without preparing again. Use the same save, checkpoint, direction, camera and roads. Start the same three-minute capture with **Ctrl+Shift+1**. Wait for the two rising tones. Exit normally and wait for the second ZIP.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels the current manual capture. If the launcher closes unexpectedly, use **4 · Recover**. Partial runs cannot establish a successful prediction.

Send both Desktop ZIPs, one Diagnostic and one Clean. If you notice a missing surface, flicker, incorrect lighting or a new hitch, include its approximate time. Discovery is automatic. No extra profile or road hotkey is needed.

## Read the results

Start with `test50-stream.csv` in the **Clean** ZIP. Each row covers one mesh and pixel shader pair in a completed manual capture. Keep the two template pairs separate from the `f526` surface pair.

| Field | What it answers |
|---|---|
| `Samples`, `Packets`, `BeforeScore`, `Scored` | How many observations had inputs, a candidate prepared before reading the reference, and a valid comparison? Missing inputs, missing stored models and conflicts have separate counts. |
| `PackedMoving` / `Moving` | Did every position from the compact PC mesh agree in a changed view? Clipping must agree, projection error must stay within 0.25 pixels and projected depth error within 0.00001. |
| `PrimaryExact`, `PrimaryNear` | Did all non-position vertex bytes match exactly or only within tolerance? Near includes exact. Only the predetermined method can earn a complete match. |
| `GridHits`, `GridMismatch` | How many probe points did the mesh cover and where did coverage, facing or depth disagree? The 32 × 18 grid and one lower-center point sample triangles before occlusion. A small or off-screen mesh can pass with zero hits. |
| `Complete`, `ExactStream` | Did the moving mesh match ordered indices, positions, exact attributes and all sampled points? ExactStream additionally requires bit-exact positions. |
| `ConsistentCompleteModels` | How many earlier models passed in at least two separate epochs with no contradictory scored motion or model conflict? Check the unscored counts alongside this number. |
| `ConsistentCompleteCenterModels` | Did a consistent model also cover pixel (960, 821) on a complete match? A car or other object could cover this point. Road identity and visibility still need independent confirmation. |

**Follow the road probe.** Start with `ReferenceCenter`, the number of original draws whose projected triangles contained the lower-center point with all three vertices in depth range. Each gets one outcome in order. Check for a missing input packet or stored model, an unscored or stationary draw, a position failure, an attribute failure, or a grid disagreement. `CenterUnconfirmed` covers complete comparisons where the new grid did not confirm the point. `CenterConfirmed` requires both tests. `CompleteWithHits` counts complete draws covering at least one sampled point anywhere on screen.

Use `test50-stream-models.csv` for contradictory views and repeat counts. In `test50-stream-methods.csv`, method 1 retains the template attributes and updates three fields on surfaces with the change in object origin. The other methods test alternative explanations for those fields. `CameraPassedDraws` counts failed position predictions that fit another camera window. Neither search changes the primary result. The earlier camera benchmark remains in `test50-proof.csv`. A missing report is inconclusive.

**Actual skips require render evidence.** Check `Verified` in `test50-direct.csv` and `FullStored` in `test50-readiness.csv` alongside their receipts. Both drives use local geometry. Their timing difference cannot measure the benefit of a replacement.

## Compute and storage

Diagnostic reports sampled buffer use for five compute programs in `test50-compute-history.csv` and `test50-compute-tiles.csv`. These distinguish shared data from separate indirect argument ranges and track partial or ambiguous overlap. Binding order alone cannot establish execution dependencies. The [reference timings](reference.csv) come from the Test 49 Diagnostic drive.

Leave SharedCache intact. Diagnostic can train the existing `pc-matrix49.local` store and read compatible `pc-pose48.local` calibrations. Clean reads prior models without training. Test 50 keeps the packed mesh in memory and adds no second copy of the cache on disk.
