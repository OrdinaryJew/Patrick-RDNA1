# Patrick 1.0.2 · Test 51

**Can the GPU reconstruct a stored mesh before its original expansion runs?** In [Test 50](../../docs/development-log.md#test-50-driving-results), Patrick built complete PC vertex streams for some previous models on the CPU after GPU work finished. Test 51 runs a small compute shader on selected draws earlier, using the same draw's object and camera inputs.

The shader writes a private vertex buffer and triangle list. The original draw still renders the scene. Expect normal visuals without highlighting. The first eligible draw may hitch when the shader compiles. This experiment adds some work and cannot measure recovered frame time.

## Run two drives

Keep the existing install, save, shader cache and SharedCache. Close other Patrick windows and recording software. In Windows PowerShell run the following commands.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test51.cmd
~~~

Check that the menu says **Test 51** and **`8bb098479506`**. Both profiles use native 1920 × 1080 and the same graphics settings.

1. Select **1 · Prepare** once. Wait for cache preparation and cleanup to finish.
2. Select **2 · Diagnostic**. Start from your usual save. Press **Ctrl+Shift+1** once at the usual checkpoint. Drive your normal route for three minutes, keeping the usual camera. Wait for the end of recording and the three low sensor tones. Exit normally and leave Patrick open until the Desktop ZIP is ready.
3. Go straight to **3 · Clean** without preparing again. Use the same save, checkpoint, direction, camera and roads. Start the same three-minute capture with **Ctrl+Shift+1**. Wait for the two rising tones. Exit normally and wait for the second ZIP.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels the current manual capture. If the launcher closes unexpectedly, use **4 · Recover**. Partial runs cannot establish a successful prediction.

Send both Desktop ZIPs, one Diagnostic and one Clean. If you notice a missing surface, flicker, incorrect lighting or a new hitch, include its approximate time. Discovery is automatic. No extra profile or road hotkey is needed.

## Read the results

Start with the **Clean** ZIP. Use the Diagnostic ZIP for the larger sample and compute measurements. Keep `4438`, `674b` and `f526` separate. The last pair includes large surfaces and is our main road candidate. A shader family alone does not identify an object.

### Did Patrick reconstruct the mesh on the GPU?

In `test51-device.csv`, read the columns in this order.

| Evidence | Meaning |
|---|---|
| `Samples`, `Packets`, `NoPrior`, `NoPacket`, `NotRun` | Counts for sampled draws, captured inputs, missing stored models, missing input data for a stored model and cases without a device result. |
| `Scored`, `Stale`, `Conflict`, `IndexMismatch`, `Invalid` | The CPU checks the returned draw ID, model number, vertex count, triangle order and numeric validity after the GPU finishes. A mismatched receipt cannot earn a match. |
| `Positions`, `Attributes` | Did the generated positions meet all coordinate, clipping, quarter-pixel and 0.00001 depth tolerances? Did every other vertex byte match? |
| `Complete`, `ExactStream` | Complete requires a changed view, correct indices and positions, bit-exact attributes and zero sampled grid disagreements. ExactStream also requires bit-identical positions. |
| `CompleteWithHits`, `CompleteCenter` | Did a complete mesh cover a sample? Did both the original and reconstructed geometry cover pixel (960, 821)? Coverage is measured before occlusion. A draw outside the grid can pass without a hit. |
| `RepeatModels`, `RepeatCoveredModels`, `RepeatCenterModels` | Which stored models passed in at least two different epochs without a recorded contradiction? Check the unscored rows alongside them in `test51-device-models.csv`. |
| `ReferenceCenter`, `CenterConfirmed` | How many original draws crossed the road probe and how many passed the GPU comparison there? The other Center columns distinguish input, model, position, attribute and coverage problems. |

### What about large surfaces?

`test51-clipping.csv` checks draws where one or more vertices could not be projected in front of the camera. It compares the clipped polygons on the CPU for both prediction paths. Read the Cpu and Gpu rows independently. The same draw may occur once on each path.

A `Match` requires agreement in the visible geometry after clipping. Check `MatchWithHits` and `MatchCenter` for coverage. `Complete` also requires motion and exact attributes. Fully clipped draws and degenerate polygons cannot produce a match on their own. These results stay separate from the all-vertices-in-front measurement above.

`test51-stream.csv` preserves the Test 50 CPU reference. `test51-attrs.csv` tests up to 32 alternatives for the changing surface fields at byte offsets 44, 48 and 52. The methods and words reports distinguish what the stored model predicts from relationships visible only in the original output. Exploratory matches cannot change the GPU score.

### How much work was skipped?

Check `Verified` in `test51-direct.csv` and `FullStored` in `test51-readiness.csv` with their render receipts. The new comparison path does not skip expansion or issue the visible draw. Neither drive disables the cache. A timing difference between them cannot establish time saved.

Diagnostic adds `test51-compute-flow.csv` and `test51-compute-feedback.csv`. They track the exact dispatch associated with overlapping buffer ranges and distinguish possible loads, stores and atomic operations. Recorded bindings and shader instructions cannot establish which bytes actually changed. See the [Test 50 reference](reference.csv) for GPU timings.

Keep SharedCache in place. The GPU bank and comparison buffers live in memory. The reports contain measurements and local identifiers. Send only the two launcher-created ZIPs.
