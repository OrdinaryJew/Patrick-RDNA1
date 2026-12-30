# Patrick 1.0.2 · Test 58

**Run one Diagnostic drive.** In [Test 57](../../docs/development-log.md#test-57-driving-results), a CPU calculation that included object orientation recovered all 36 failed position predictions on seven rotating models. Test 58 checks whether the GPU can also reproduce the covered pixels, depth and interpolated fields. The original expansion and draw still run. Expect the same 1080p image and full effects.

## Run on Windows

Close earlier Patrick sessions. Keep the current installation, SharedCache and save. From your Patrick checkout in PowerShell, run

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test58.cmd
~~~

Check the menu for **Test 58** and build **`45967301259a`**.

1. Select **1 · Prepare** once. Let it return to the menu.
2. Select **2 · Diagnostic**. Load the usual save and use the same vehicle camera. The first eight minutes record automatically.
3. At the usual checkpoint press **Ctrl+Shift+1** once. Drive the normal three-minute route, including the usual turns. Keep the road in view.
4. After the three low tones, exit normally. Keep the launcher open until the Desktop ZIP appears. Share the **T58 Diagnostic ZIP**. If you see a visual problem, include its approximate time.

Skip **3 · Clean** for this comparison. **Ctrl+Shift+0** cancels the manual recording. Use **4 · Recover** for an interrupted session.

## What to check

The GPU generates two position streams from one earlier model and the same current inputs. One uses translation alone. The other uses the full object basis, including rotation and scale. A separate CPU calculation uses higher precision. After the original draw finishes, Patrick compares all three predictions with its output.

| File in the ZIP | How to interpret it |
|---|---|
| `test58-basis.csv` | Start with `RotatedPairs`, `RotatedWins` and `RotatedLosses`. A win means only the new method matched. A loss means only translation matched. Both methods must have a completed pixel comparison. Zero rotated pairs leaves the question open. |
| `test58-basis-models.csv` | Look for repeated covered matches in different epochs on the same model. Check losses on unchanged orientations too. Model numbers are local to this launch. |
| `test58-footprint.csv` and `test58-input-audit.csv` | Review the translation control, input warnings, object copies and pass and constant checks. These input checks remain independent of pixel agreement. |
| `test58-frame-budget.csv`, `test58-target-pairs.csv` and `test58-compute-hot.csv` | Compare whole-family costs with the main GPU workload. A matched prediction alone cannot establish time saved. |

`CpuOnly` counts covered comparisons where the higher-precision calculation matched and the new GPU result failed. Check `FieldMismatch`, `Lost`, `Added` and `DepthMismatch` to locate the disagreement. Empty results, missing receipts and comparisons over budget cannot count as wins.

The pixel comparison models smooth interpolation before occlusion. It cannot confirm the final material, identify a road or establish that every input is safe to reuse.
