# Patrick 1.0.2 · Test 47

**Can Patrick identify a PC mesh before the original expansion starts?** In [Test 46](../../docs/development-log.md#test-46-driving-results) Patrick recognized stored geometry after the GPU produced it. This test moves the selection earlier, records whether it was correct, and checks which inputs still prevent an actual skip.

## Run two drives

Use the existing Patrick installation, save and SharedCache. Close other copies of Patrick and video recording software. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test47.cmd
~~~

Check for **Test 47** and build **`138c3cdd4c44`**. Keep the game, driver, save, camera, direction and route as consistent as possible. Both drives enable stored geometry, shared indexing, full effects and native 1920 × 1080.

| Menu | What to do |
|---|---|
| **1 · Prepare** | Run once. Reuse compatible shader entries, driver history and discoveries. Wait for cache cleanup and the menu to return. |
| **2 · Diagnostic** | Start at the usual checkpoint. This drive learns links from mesh inputs to qualified templates. When it ends, wait for the Desktop ZIP. |
| **3 · Clean** | Start a fresh launch on the same route. This drive loads the new links and checks selected meshes with most probes off. Go straight from 2 to 3. |
| 4 · Recover | Collect a partial report if a run was interrupted. A partial run cannot confirm success. |
| 5 · Exit | Close the menu. |

For each drive, press **Ctrl+Shift+1** once at the checkpoint. Keep driving for **three minutes** through the end tones. **Ctrl+Shift+0** cancels a recording. The first eight minutes record automatically and the manual segment provides the matched checkpoint. Exit the game normally and keep the launcher open until the ZIP is ready.

Send the **Diagnostic** and **Clean** Desktop ZIPs. Include the approximate time of any missing surfaces, flashing, seams or shadow errors. Patrick handles discovery automatically. Keep the local cache and projections on this PC.

## Reading the results

| Evidence | Meaning |
|---|---|
| **New links** in Diagnostic | An immutable input was associated with a previously validated or newly qualified template. A repeated validation can use a link already recorded earlier. |
| **ModelsAtLaunch** in `test47-roots.csv` | Number of PC mesh candidates assembled on this launch using the local index and active templates. The count applies to the whole process. Do not sum it across rows. |
| **Selected before expansion** | Patrick chose an indexed PC mesh before dispatch. Counts include only sampled draws with a usable completed comparison. |
| **Confirmed after expansion** | The chosen mesh matched the triangle indices and vertex attributes and passed reconstruction using three or four live anchors. This check required the original GPU result. |
| **BodyChanged** or **PoseFailed** | The geometry changed or the predicted coordinates failed verification. Further selection of this model is disabled for the session. |
| **VerifiedPrior** and **VerifiedOnline** in `test47-direct.csv` | Direct draws verified against stored or current-session records. **Visible** counts those with passing depth samples. |
| **FullStored** in `test47-readiness.csv` | Sampled indirect expansions skipped. Require **ReceiptsValid**. Index reuse with live vertices is counted separately. |

**A confirmed selection alone saves no measured GPU time.** Both profiles keep the same graphics settings. Use the Clean manual segment for performance. The difference between Diagnostic and Clean cannot isolate replay savings.

### SharedCache

Leave the existing cache in place. Preparation reuses compatible files and checks the Test 46 comparison index. Cleanup preserves both current and previous comparison data and removes recognized stale records. Changed variants may still need preparation.

- `PatrickGeometry24\pc-templates46.local` stores compact indices, attributes and reconstruction weights. Test 47 keeps this format.
- `PatrickGeometry24\pc-root47.local` links qualified mesh inputs to those templates. A new installation of Test 47 starts with no links, even when templates exist. Diagnostic can add or revoke links. Clean opens them read-only.
- The local index is capped at 2,048 keys. Model data remains on the PC. The performance ZIP contains measurements and process-local identifiers.

### Other checks

Diagnostic groups GPU-only inputs from one command in `test47-join.csv` and `test47-join-sites.csv`. A repeated group can still omit inputs. The **Stop** column records where inspection ended. A missing sample provides no evidence of stability.

`test47-layouts.csv` lists draws where one of the tested source layouts could reconstruct the held-out vertices. Multiple fits remain ambiguous. `test47-fit.csv` distinguishes changes in attributes, vertex order and coordinates.

`test47-compute-uses.csv` follows the first later sampled use of an output on the same command list and checks the program for reads, stores or atomic instructions. Neither a matching resource nor an overlapping write proves the first computation can be removed.

Clean checks at most 128 completed draws. It favors shader families with active templates, reserves some opportunities for discovery and relaxes the preference when a suitable draw does not arrive. The checks add some overhead. Their hit rate cannot estimate the percentage of the map replaced.

A green geometry preview still requires a qualifying visible draw. Check its timestamp. Neither an input match nor a successful projection establishes road identity.

[Native changes](runtime.patch) · [Windows build](build.json) · [Implementation notes](../../docs/development-log.md#test-47-implementation)
