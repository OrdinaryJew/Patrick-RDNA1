# Patrick 1.0.2 · Test 48

**Can a cached PC mesh move with the camera without borrowing any positions from the current expanded mesh?** In the [Test 47 Clean drive](../../docs/development-log.md#test-47-driving-results), 51 early selections matched after expansion. Checking those draws still took 195 live vertex positions. Test 48 tests every vertex independently using constants associated with the same draw and calibration data from an earlier observation.

## Run two drives

Keep the existing install, save, shader cache and SharedCache. Close other Patrick windows and recording software. In Windows PowerShell run the following commands.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test48.cmd
~~~

Check that the menu says **Test 48** and **`e92f0dd25bc5`**. Both profiles use native 1920 × 1080 and the same graphics settings.

1. Select **1 · Prepare** once. Wait for cache preparation and cleanup to finish.
2. Select **2 · Diagnostic**. Start from your usual save. Press **Ctrl+Shift+1** once at the usual checkpoint. Drive your normal route for three minutes, keeping the usual camera. Wait for the end of recording and the three low sensor tones. Exit normally and leave Patrick open until the Desktop ZIP is ready.
3. Go straight to **3 · Clean**. Use the same save, checkpoint, direction, camera and roads. Start the same three-minute capture with **Ctrl+Shift+1**. Wait for the two rising tones. Exit normally and wait for the second ZIP.

The first eight minutes record automatically. **Ctrl+Shift+0** cancels the current manual capture. If the launcher closes unexpectedly, use **4 · Recover**. Partial runs cannot establish a successful prediction.

Send both Desktop ZIPs, one Diagnostic and one Clean. If you notice a missing surface, flicker, incorrect lighting or a new hitch, include its approximate time. Discovery is automatic. No extra profile or road hotkey is needed.

## How to read the results

| Report | What it shows |
|---|---|
| `test48-roots.csv` | How often Patrick selected a stored mesh before expansion and verified its geometry and pose afterward. |
| `test48-pose.csv` | How many confirmed draws supplied usable inputs, how many had an earlier calibration and how many passed all vertex checks. |
| `test48-pose-methods.csv` | Which input and formula worked when exactly one hypothesis passed. This file is written only if there is a unique match. |
| `patrick-pose48-stats.txt` | Per-process model labels, repeat observations, surviving formulas, projection errors and the screen bounds of vertices inside the view. |
| `test48-compute-ranges.csv` | Up to two subsequent sampled contacts with a compute output, including buffer ranges and image subresources. Diagnostic only. |
| `test48-direct.csv` and `test48-readiness.csv` | Actual direct and indirect skips. Check `Verified` and `FullStored` respectively, along with valid receipts. |

Start with **TestedDraws**. A zero here can mean the matching input snapshot or a prior calibration was missing. If it is positive, compare **PassedDraws**, **UniqueDraws** and **UniquePriorDraws**. That last count requires a calibration from an earlier launch and one passing formula. Multiple formulas can fit the same draw. A trial is a formula applied to a draw, so counts of trials can far exceed draw counts.

For repeatability, group the stats by model within one launch. Check the number of models with at least two moving epochs. A single common hypothesis across multiple moving epochs is stronger evidence than a unique match in one draw. A draw with no usable projection does not earn a match. The process-local labels cannot identify the same road across sessions.

### What the current experiment proves

Patrick generates candidate positions from stored relative coordinates, calibration from an earlier draw and newly sampled shader inputs. The comparison takes place on the CPU after the original GPU draw finishes. It checks all vertices, including the former anchors. A pass requires a changed pose, coordinate and clipping agreement, screen error at most 0.25 pixels and normalized depth error at most 0.00001. This selection of samples favors known meshes.

**These predictions do not issue replacement draws.** The old input checks still control real skips. A projection match gives no measured GPU savings. Screen bounds do not prove visibility, material identity or road coverage. A future replacement needs a reliable transform available in time for rendering, verified attributes and pass identity, a visible replacement draw with the original expansion suppressed, and matched performance measurements.

### Local data

The existing `pc-templates46.local` and `pc-root47.local` remain in SharedCache. Diagnostic can write provisional calibration records to `pc-pose48.local` for validated models. Records are keyed to the input, PC geometry, basis and input site. The file is limited to 16,384 records, about 3 MiB. Clean reads it without adding training records. Keep these local files on the PC. The reports contain measurements and omit the original vertex and constant buffers.

[Development log](../../docs/development-log.md#test-48-implementation) · [Native changes](runtime.patch) · [Windows manifest](build.json)
