# Patrick 1.0.2 · Test 44

Test 44 checks whether Patrick can submit a direct indexed draw from verified local geometry and leave out the original expansion and indexing work. [Test 43](../../docs/development-log.md#test-43-driving-results) produced zero verified keys. Success here requires a completed GPU command.

## Run two drives

Use the existing Patrick installation, save and SharedCache. Close other copies of Patrick and video recording software. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test44.cmd
~~~

Check for **Test 44** and build **`7a3f872ef305`**. Keep the game, driver, save, camera, direction and route as consistent as possible. Both drives enable stored geometry, shared indexing, full effects and native 1920 × 1080.

| Menu | What to do |
|---|---|
| **1 · Prepare** | Run once. Reuse compatible shader entries, driver history and discoveries. Wait for cache cleanup and the menu to return. |
| **2 · Diagnostic** | Start at the usual checkpoint. This drive checks input bytes, records GPU timing and saves geometry observations. When it ends, wait for the Desktop ZIP. |
| **3 · Clean** | Start a fresh launch on the same route. This drive checks performance with heavy diagnostic probes off. It can load discoveries from the first drive. Go straight from 2 to 3. |
| 4 · Recover | Collect a partial report if a run was interrupted. A partial run cannot confirm success. |
| 5 · Exit | Close the menu. |

For each drive, press **Ctrl+Shift+1** once at the checkpoint. Keep driving for **three minutes** through the end tones. **Ctrl+Shift+0** cancels a recording. The first eight minutes record automatically and the manual segment provides the matched checkpoint. Exit the game normally and keep the launcher open until the ZIP is ready.

Send the **Diagnostic** and **Clean** Desktop ZIPs. Include the approximate time of any missing surfaces, flashing, seams or shadow errors. Patrick handles discovery automatically. Keep the local cache and projections on this PC.

## What counts as a bypass

The two paths produce separate evidence for each complete three-minute manual capture. Missing, malformed or unmatched evidence cannot confirm a bypass.

| Report | What to look for |
|---|---|
| `test44-direct.csv` | A positive **Verified** count means sampled direct commands completed and the copied geometry bytes matched the admitted record. **Visible** counts verified draws with samples that passed depth and stencil. |
| `test44-readiness.csv` | **FullStored** counts sampled indirect skips when **ReceiptsValid** is true. **SourceKeys** and **ResidentKeysAtLaunch** describe verification and residency. |
| `test44-transform.csv` | Diagnostic only. Compare the input-based model with retrospective shape and attribute matches. The three groups can overlap. Only held-out predictions test generalization. |
| `test44-compute-hot.csv` and `test44-compute-views.csv` | Diagnostic only. Historical costs for two main-queue programs and the outcome of previously unresolved image bindings. |
| `test44-summary.csv` | Use the Clean manual segment for frame time, FPS and the long frame distribution. |

**Captured** means Patrick sampled an original draw with verified inputs. A captured draw still has to pass packing and storage checks. **VerifiedPrior** and **VerifiedOnline** separate direct records admitted at startup from records qualified during this session. **VerifiedTriangleSlots** includes empty slots before the last active triangle. **MeanDrawUs** measures the sampled indexed draw interval, including query overhead. It cannot establish avoided GPU time.

A single directly submitted group can qualify when the inputs, build, layout and program pair agree, two distinct observations produce identical geometry, and the record is resident. A conflicting observation disables reuse. Newly stored geometry can enter the GPU bank on the next launch. Clean reads the bank without teaching it. If the camera changes the positions or a view cannot be verified, Patrick keeps the live path.

A passed visibility query does not identify a road. No screen-space guess or predicted transformation can authorize a cached draw. Both profiles enable replay, so a future controlled comparison on a repeatable route is needed to measure savings.

## Check the green preview

After a qualifying drive, look for the launcher message with the full path to `PatrickGeometry24\patrick-direct44.png` in the active cache. The preview is generated locally from a verified direct draw with passing samples, valid timing and one matching geometry record. Diagnostic can also produce `patrick-highlight42.png` for the indirect path. The image shows the submitted triangles before occlusion. It is not a screenshot. A previous preview can still exist when there is no new match, so check the console message and timestamp. Neither image goes into the Desktop ZIP.

## Cache compatibility

Keep SharedCache in place. Option 1 reuses compatible entries and cleans recognized obsolete files. Diagnostic can compact the CPU input archive when it approaches capacity. It checks the replacement before installing it and keeps retained IDs stable. After compaction Test 43 skips the upgraded CPU archive and its input atlas. Test 44 continues using the existing geometry, shader and driver caches subject to their normal compatibility checks. Keep raw geometry, shader data and the save local.

[Native changes](runtime.patch) · [Pinned Windows package](build.json) · [Development log](../../docs/development-log.md#test-44-implementation)
