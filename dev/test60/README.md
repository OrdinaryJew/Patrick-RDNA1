# Patrick 1.0.2 · Test 60

**Run one Diagnostic drive at native 1080p.** Keep the current installation, usual save, full effects and SharedCache. Patrick will draw a compact copy of selected surfaces into a private buffer. You should see the ordinary scene throughout. The [Test 59 drive](../../docs/development-log.md#test-59-driving-results) explains why the overlap check matters.

## Run on Windows

Close any earlier Patrick session. From the existing checkout, run these commands in PowerShell.

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test60.cmd
~~~

Check that the menu says **Test 60** and shows **`7e1d29941312`**.

1. Choose **1 · Prepare** once. Wait for the menu to return.
2. Choose **2 · Diagnostic**. Load the usual save and use the same vehicle camera. The first eight minutes record automatically.
3. Press **Ctrl+Shift+1** once at the usual checkpoint. Drive the same three-minute route, including the usual turns.
4. Wait for the three low tones and exit normally. Keep the launcher open until the **T60 Diagnostic ZIP** appears on the Desktop. Share that ZIP. If a surface flickers or disappears, include the approximate time.

Skip **3 · Clean** for this test. Use **Ctrl+Shift+0** to cancel the manual capture or **4 · Recover** for an interrupted session. Keep the cache so Patrick can check models from earlier drives.

## What the new report measures

The lower-center check uses a 320 × 180 area of the 1920 × 1080 view. The worker compares a local draw containing only positions and indices with a repeatable reference. The test includes layers that the scene may hide.

| In `test60-depth.csv` | Meaning |
|---|---|
| `CoveredCrops` and `Admitted` | Areas with samples on either side and the subset with a valid reference, independent repeat and depth record. Check missing rows, failed repeats and overflows first. |
| `FullGeometry` | Complete comparisons that kept the fixed data, coverage, triangle identities, winding, layer order and depth within tolerance. |
| `ExactGeometry` | The subset with bit-identical depth on every layer. |
| `Equal`, `Close` and `Separated` | Overlapping pixels grouped by the difference between minimum and maximum reference depth. Close means a nonzero difference of at most 0.00001. |
| `OrderMismatch` | Pixels where the depth order changed or a tie appeared or disappeared. These fail even if the depth difference is small. |
| `CenterFull` | Passing areas where every layer at pixel (960, 821) has a triangle normal within roughly 20 degrees of either Z direction in the local model. |
| `RepeatedCenterModels` | Models meeting that point check in at least two distinct epochs, with no failed point checks or incomplete geometry evidence. Inspect `test60-depth-models.csv` for each model. |

A passing model is a candidate for a visibility check. Other flat surfaces can pass. The [implementation notes](../../docs/development-log.md#test-60-implementation) describe the checks still needed before Patrick can replace a visible road. The separate material inputs, source checks and live reuse counts remain in the perspective, readiness and static evidence reports.
