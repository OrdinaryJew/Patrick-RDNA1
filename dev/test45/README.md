# Patrick 1.0.2 · Test 45

[The previous drives](../../docs/development-log.md#test-44-driving-results) found no complete mesh skips. Test 45 checks two common buffer formats that Patrick previously rejected and investigates why otherwise similar geometry changes between frames. The Clean drive is the performance measurement.

## Run two drives

Use the existing Patrick installation, save and SharedCache. Close other copies of Patrick and video recording software. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test45.cmd
~~~

Check for **Test 45** and build **`a650c187e170`**. Keep the game, driver, save, camera, direction and route as consistent as possible. Both drives enable stored geometry, shared indexing, full effects and native 1920 × 1080.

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
| `test45-direct.csv` | A positive **Verified** count means sampled direct commands completed and the copied geometry bytes matched the admitted record. **Visible** counts verified draws with samples that passed depth and stencil. |
| `test45-readiness.csv` | **FullStored** counts sampled indirect skips when **ReceiptsValid** is true. **SourceKeys** and **ResidentKeysAtLaunch** describe verification and residency. |
| `test45-transform.csv` | Diagnostic only. Compare the input-based model with retrospective shape and attribute matches. The three groups can overlap. Only held-out predictions test generalization. |
| `test45-compute-hot.csv` and `test45-compute-views.csv` | Diagnostic only. Historical costs for two main-queue programs and the outcome of previously unresolved image bindings. |
| `test45-summary.csv` | Use the Clean manual segment for frame time, FPS and the long frame distribution. |

**Captured** means Patrick sampled an original draw with verified inputs. A captured draw still has to pass packing and storage checks. **VerifiedPrior** and **VerifiedOnline** separate direct records admitted at startup from records qualified during this session. **VerifiedTriangleSlots** includes empty slots before the last active triangle. **MeanDrawUs** measures the sampled indexed draw interval, including query overhead. It cannot establish avoided GPU time.

A single directly submitted group can qualify when the inputs, build, layout and program pair agree, two distinct observations produce identical geometry, and the record is resident. A conflicting observation disables reuse. Newly stored geometry can enter the GPU bank on the next launch. Clean reads the bank without teaching it. If the camera changes the positions or a view cannot be verified, Patrick keeps the live path.

## Read the Diagnostic results

- **Frequency of failed checks** · `test45-coverage.csv` compares logged rows with the independent attempt counter. `test45-blockers.csv` groups them by shader pair and the first failed check. A queue can drop rows. Use the observed total as the denominator.
- **Recurring device data** · `test45-witness.csv` checks how often an entire sampled GPU buffer view has the same contents in another frame. The class number is anonymous and valid only within one launch. One matching input cannot prove that the whole draw matches.
- **Motion** · `test45-motion.csv` separates repeated attributes from shape-only matches. It uses three or four vertices to predict the others, then measures position, clipping, depth and projected error on the remaining vertices. Approximate matches never authorize replay.
- **Compute** · `test45-compute-events.csv` checks the host image backing and lifetime at 14 frequently unresolved binding sites. A matching size alone cannot justify skipping a dispatch.

Both profiles enable replay. Only a later matched on/off experiment can isolate frame time saved by replay. The two ZIPs are enough for this test. Missing evidence stays unknown.

## Local previews and storage

After a verified visible direct draw with usable timing and one matching geometry record, look for the console path to `PatrickGeometry24\patrick-direct44.png`. The indirect preview uses `patrick-highlight42.png`. Check the timestamp. The green triangles show a projected draw before occlusion. Confirming a specific road still requires identifying the object in the scene. The images stay on your PC.

Use option 1 once. Keep SharedCache and the existing driver history. The normal compatibility checks still apply. Preparation keeps the Test 44 discovery comparison for migration and can remove recognized stale files. Diagnostic can compact a nearly full CPU input archive. A new input signature separates Test 45 verification records from older records. Keep raw shader files, geometry and your save local.

[Native changes](runtime.patch) · [Windows package details](build.json) · [Development log](../../docs/development-log.md#test-45-implementation)
