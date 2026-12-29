# Patrick 1.0.2 · Test 49

**Can Patrick predict the same mesh consistently on a later drive?** [Test 48](../../docs/development-log.md#test-48-driving-results) produced two promising Diagnostic draws and no successful predictions during Clean. Test 49 checks that camera calculation first. It also looks for triangles under the usual driving camera whose positions stay predictable even when their other vertex data changes.

## Run two drives

Keep the existing install, save, shader cache and SharedCache. Close other Patrick windows and recording software. In Windows PowerShell run the following commands.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test49.cmd
~~~

Check that the menu says **Test 49** and **`968fb57dcd66`**. Both profiles use native 1920 × 1080 and the same graphics settings.

1. Select **1 · Prepare** once. Wait for cache preparation and cleanup to finish.
2. Select **2 · Diagnostic**. Start from your usual save. Press **Ctrl+Shift+1** once at the usual checkpoint. Drive your normal route for three minutes, keeping the usual camera. Wait for the end of recording and the three low sensor tones. Exit normally and leave Patrick open until the Desktop ZIP is ready.
3. Go straight to **3 · Clean** without preparing again. Use the same save, checkpoint, direction, camera and roads. Start the same three-minute capture with **Ctrl+Shift+1**. Wait for the two rising tones. Exit normally and wait for the second ZIP.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels the current manual capture. If the launcher closes unexpectedly, use **4 · Recover**. Partial runs cannot establish a successful prediction.

Send both Desktop ZIPs, one Diagnostic and one Clean. If you notice a missing surface, flicker, incorrect lighting or a new hitch, include its approximate time. Discovery is automatic. No extra profile or road hotkey is needed.

## What counts as progress

Start with `test49-proof.csv` in the **Clean** ZIP. Read each shader family separately.

| Field | Meaning |
|---|---|
| `Packets`, `Scored` | Samples with both input blocks, then samples that could actually be compared. A missing packet cannot count as a failed projection. |
| `PriorPasses` / `PriorTrials` | How often the fixed camera calculation predicted every vertex using data saved before the current launch. |
| `ConsistentPriorModels` | Earlier models with successes in at least two distinct epochs, every scored observation passing the fixed formula, and no topology or template conflict recorded against that model. Inspect unscored observations separately. |
| `ContradictedModels` | Models with at least one success and a failed primary prediction or a conflict. A single successful view is weak evidence. |
| `PrimaryWithChanges` | The positions passed even though at least one other vertex field changed. Reusing that field as a constant could cause visible corruption. |
| `ConsistentPriorCenterModels` | Consistent models with at least one passing triangle over pixel (960, 821) before occlusion. Vehicles and other objects can also cover that pixel. |

`test49-proof-models.csv` keeps the successes, failures, missing evidence and common formulas for each observed model. IDs are local to the current launch. `test49-proof-methods.csv` shows the formulas separately. Bit 1 is the camera transform chosen from Test 48. The other bits are experiments, and similar arithmetic can lead to several passes on one draw. A missing report or missing measurement is inconclusive.

The **Template** path checks two families with known geometry and attributes. The **Surface** path checks the `f526` family separately. It compares the full ordered index list and tracks changed four-byte fields across the vertices. It never substitutes its saved attributes in a draw.

Patrick scores positions after the original GPU work completes. A candidate has to move from the training view, pass all coordinate and clipping checks, stay within 0.25 pixels and keep projected depth error at or below 0.00001. The live mesh supplies the reference. The prediction uses only the earlier model and new draw inputs.

**A projection pass earns zero bypass credit.** For actual skips, inspect `Verified` in `test49-direct.csv` and `FullStored` in `test49-readiness.csv` with their receipts. Both drives enable local assets. Their timing difference cannot measure how much the cache saves.

## Compute and storage

The Diagnostic ZIP includes `test49-compute-partitions.csv` when the required samples are available. It compares input ranges and output overlap for `39f0` and `f22a`, and tracks indirect group counts across `8bbc`, `bc6c` and `c7fe`. A zero count differs from an absent sample. Overlapping resources alone cannot establish duplicated work. The [timing reference](reference.csv) comes from the Test 48 Diagnostic drive.

Diagnostic can save up to 512 provisional records in `pc-matrix49.local` in SharedCache, under 4.4 MiB total. It can also use compatible calibrations from `pc-pose48.local` when their model and anchors agree. Clean reads this data without training. Leave the local files in place. Send only the two launcher-generated results ZIPs.
