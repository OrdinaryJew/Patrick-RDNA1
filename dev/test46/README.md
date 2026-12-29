# Patrick 1.0.2 · Test 46

Can Patrick save reusable geometry during Diagnostic and recognize it in the same scene after a restart? Can it prove the complete input set early enough to skip any original mesh expansion? Test 46 measures those questions separately. See [Test 45 driving results](../../docs/development-log.md#test-45-driving-results).

## Run two drives

Use the existing Patrick installation, save and SharedCache. Close other copies of Patrick and video recording software. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test46.cmd
~~~

Check for **Test 46** and build **`63251c91a2e9`**. Keep the game, driver, save, camera, direction and route as consistent as possible. Both drives enable stored geometry, shared indexing, full effects and native 1920 × 1080.

| Menu | What to do |
|---|---|
| **1 · Prepare** | Run once. Reuse compatible shader entries, driver history and discoveries. Wait for cache cleanup and the menu to return. |
| **2 · Diagnostic** | Start at the usual checkpoint. This drive records timing and learns geometry templates as meshes recur. When it ends, wait for the Desktop ZIP. |
| **3 · Clean** | Start a fresh launch on the same route. This drive checks performance with the heavy probes off. It can validate templates from the first drive. Go straight from 2 to 3. |
| 4 · Recover | Collect a partial report if a run was interrupted. A partial run cannot confirm success. |
| 5 · Exit | Close the menu. |

For each drive, press **Ctrl+Shift+1** once at the checkpoint. Keep driving for **three minutes** through the end tones. **Ctrl+Shift+0** cancels a recording. The first eight minutes record automatically and the manual segment provides the matched checkpoint. Exit the game normally and keep the launcher open until the ZIP is ready.

Send the **Diagnostic** and **Clean** Desktop ZIPs. Include the approximate time of any missing surfaces, flashing, seams or shadow errors. Patrick handles discovery automatically. Keep the local cache and projections on this PC.

## How to read the results

| Console or CSV field | What it proves |
|---|---|
| **Saved** in `test46-templates.csv` | Diagnostic stored a compact geometry template after two successful checks against different later poses. |
| **ActiveAtLaunch** | The process read usable entries from the local template file. An empty inventory on the first Diagnostic is expected. |
| **PriorValidated** | A completed draw on this drive matched a template from a previous launch and passed the position and projection checks. Its live expansion still ran. |
| **VerifiedPrior** and **VerifiedOnline** in `test46-direct.csv` | Sampled direct draws using prior or current-session records completed with the expected geometry. **Visible** counts verified draws with passing samples. |
| **FullStored** in `test46-readiness.csv` | Sampled indirect mesh expansions skipped, meaningful only if **ReceiptsValid** is true. |
| **IndexedWithLiveAttributes** | Reused indices with live vertex work. This count stays outside the full skips. |
| **AverageFPS**, **MeanFrameMs** and **P99ms** in `test46-summary.csv` | Use the Clean manual segment for performance. Both profiles enable replay, so subtracting the two timings cannot isolate savings. |

### What gets saved

Patrick stores compact triangle indices, non-position vertex attributes and reconstruction weights for three or four live anchors. It checks the shader pair, stride, source topology and attribute bytes. During learning, changing poses must agree within one render pass. A conflicting prediction stops reuse of that template. Raw clip positions never become a static world model.

The file `PatrickGeometry24\pc-templates46.local` remains inside the active SharedCache, outside the Desktop ZIP. Its limit is 1,024 distinct keys. Clean reads the file without adding to it. To check cross-launch behavior, Clean can sample at most one eligible completed draw every 16 presents, up to 128 samples over the session. The extra copies may add a small amount of overhead. A zero sample count can mean there were no qualifying draws in the sampled windows.

The pass identifier changes on every launch. A previous template match is a retrospective reconstruction result. It cannot identify the object as a road, authorize a replacement or measure time saved. Only the independent exact-input renderer can replace work on screen.

### Diagnostic reports

- `test46-blockers.csv` groups the first failed input check by shader pair and descriptor. See `test46-coverage.csv` for the raw sample count, its difference from the native counter and any truncated tail.
- `test46-follow.csv` records the next obstacle after a device-only view. Even if the remaining views pass inspection, that first view still blocks replay.
- `test46-motion.csv` and `test46-template-pairs.csv` separate prediction quality by shader family. A good fit for one family cannot be generalized to every mesh.
- `test46-compute-events.csv` and `test46-compute-epochs.csv` distinguish a changing binding slot from a changing image object. Object identity cannot establish that the image contents stayed the same.

### Cache and previews

Option 1 reuses compatible pipeline history, shaders and geometry. It checks the Test 45 comparison index and preserves the current and previous comparison while cleaning recognized older artifacts. Changed shader variants can still require preparation. Keep your save and SharedCache in place.

Look for a new preview path in the console only after a qualifying visible draw. Direct geometry uses `patrick-direct44.png` and indirect geometry uses `patrick-highlight42.png`. The green geometry preview stays local. Check its timestamp before interpreting it.

[Native changes](runtime.patch) · [Windows package details](build.json) · [Implementation notes](../../docs/development-log.md#test-46-implementation)
