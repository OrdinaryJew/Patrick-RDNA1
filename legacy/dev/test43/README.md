# Patrick 1.0.2 · Test 43

Can the RX 5500 XT use stored vertices and indices to skip an entire mesh expansion? In [Test 42](../../docs/development-log.md#test-42-driving-results), the renderer matched some complete results after doing that work. This test targets the checks required to choose the stored draw earlier.

## Run two drives

Use the existing Patrick installation, save and SharedCache. Close other copies of Patrick and video recording software. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test43.cmd
~~~

Check for **Test 43** and build **`9617da429315`**. Keep the game, driver, save, camera, direction and route as consistent as possible. Both drives enable stored geometry, shared indexing, full effects and native 1920 × 1080.

| Menu | What to do |
|---|---|
| **1 · Prepare** | Run once. Reuse compatible shader entries, driver history and discoveries. Wait for cache cleanup and the menu to return. |
| **2 · Diagnostic** | Start at the usual checkpoint. This drive checks input bytes, records GPU timing and saves geometry observations. When it ends, wait for the Desktop ZIP. |
| **3 · Clean** | Start a fresh launch on the same route. This drive checks performance with heavy diagnostic probes off. It can load discoveries from the first drive. Go straight from 2 to 3. |
| 4 · Recover | Collect a partial report if a run was interrupted. A partial run cannot confirm success. |
| 5 · Exit | Close the menu. |

For each drive, press **Ctrl+Shift+1** once at the checkpoint. Keep driving for **three minutes** through the end tones. **Ctrl+Shift+0** cancels a recording. The first eight minutes record automatically and the manual segment provides the matched checkpoint. Exit the game normally and keep the launcher open until the ZIP is ready.

Send the **Diagnostic** and **Clean** Desktop ZIPs. Include the approximate time of any missing surfaces, flashing, seams or shadow errors. Patrick handles discovery automatically. Keep the local cache and its projection on this PC.

## Read the result

Start with `test43-readiness.csv` in each ZIP. It reports completed manual segments with a matching clock. Blank or missing evidence is inconclusive.

| Field | What it tells you |
|---|---|
| `SourceAttempts` and `SourceKeys` | How many checks ran and how many inputs Patrick could fully verify. A key alone says nothing about the draw outcome. |
| `ResidentKeysAtLaunch` | Confirmed keys with a corresponding GPU bank entry at startup. Newly captured rows can enter the bank on the next launch. |
| `PriorOffers` and `SessionOffers` | Selections offered before the live argument check. An empty or multi-group draw can reject an offer. |
| `FullStored` | Confirmed sampled skips with a matching stored draw. Count these only when `ReceiptsValid=True`. A zero means no confirmed skip in the sample. |
| `IndexedWithLiveAttributes` | Draws that still needed live vertex work. These are separate from full replacements. |
| `StoredQueriesPassingDepthStencil` | Diagnostic stored draws with passing samples. A positive count adds visibility evidence. |
| `SessionCandidateCharts` | Potential static surfaces. Road identity requires separate confirmation. |

The renderer reads the full immutable sampler state and verifies selected descriptors on both sides of the private copy. Each confirmed key needs matching complete output from separate observations. A conflicting row disqualifies that key. The current indirect count must be exactly one. Missing, mutable or unsupported inputs stay on the original path.

`test43-device.csv` groups diagnostic GPU observations by shader pair, stride, descriptor site, byte length and direct or indirect command. For a 64-byte view at word offset 8, each bit in `ChangedWordUnion` identifies a 32-bit word that changed across a matching shape. A GPU sample cannot authorize replay.

The detailed evidence lives in `test43-gates.csv`, `test43-static-evidence.csv` and `test43-outcomes.csv`. If a confirmed stored draw passes the visibility query and has verifiable local data, Patrick writes a green projection to the active cache under `PatrickGeometry24\patrick-highlight42.png`. The filename is shared with Test 42. Check the current run's console message before using an existing image. The projection shows the submitted triangles before occlusion.

Use the Clean report for frame times. The two drives vary instrumentation and can load different geometry. Measuring milliseconds recovered by replay requires a matched comparison with replay disabled.

## Cache behavior

Option 1 keeps the compatible shader format and reads the previous Test 42 discovery index only when it matches the pinned predecessor. Cleanup checks ownership, replacements and file locks. It retires obsolete verified comparison indexes and completed temporary files while preserving active data, uncertain files and the migration source. Never clear SharedCache between the drives.

[Build identity](build.json) · [Native changes](runtime.patch) · [Menu](../../Patrick-Test43.cmd) · [Development log](../../docs/development-log.md)
