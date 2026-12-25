# Patrick 1.0.2 · Test 18

The target is **60 ms average frame time** (about 16.7 FPS) on the manual driving route at native 1920×1080. Use the **Clean** drive to measure performance and **Diagnostic** to investigate where time goes.

## Start in Windows PowerShell

Keep your working Patrick 1.0.1 installation, launcher save and previous test caches. Close Patrick, the game, OBS and AMD Developer Panel. Each drive starts from a fresh copy of the launcher save. Progress in a test drive stays separate.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check your local branch and changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test18.cmd
```

Check that the menu says **TEST 18**. The native build identifier is **80489ed33215**. The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. For another location, run `.\dev\test18\Start.ps1 -GameExe 'FULL_PATH_TO_EXE' -Preload`. Keep the same path and remove `-Preload` for Diagnostic or replace it with `-Clean` for Clean.

## Run in order

1. Choose **1 · Verify and repair cache**. Let it return to the menu. If the mirror fails, follow the GitHub download prompt and leave the requested ZIP unopened. Preparation can finish with skips for unsupported variants. If verification fails, keep the error text and retry **1**.
2. Choose **2 · Diagnostic**. Let the game finish loading. At the usual checkpoint press **Ctrl+Shift+1** once and drive the same route for three minutes. Use the same camera and driver as Test 17. **Ctrl+Shift+0** cancels only the manual segment. The automatic eight minutes start at the first game present and can overlap the manual segment. Let both finish.
3. Exit the game normally. **Keep both windows open until the Desktop ZIP is ready**. Choose **3 · Clean** and repeat the same manual drive. Avoid rerunning preparation between comparisons.
4. For additional comparisons, **7** disables only triangle reuse. **6** disables both generated layouts and triangle reuse. Repeat **3** if the differences are small. **4 · AMD Profile** is a separate diagnostic run. It searches for the installed AMD tools and requests a single GPU trace at frame **5,500** to allow more time for pipeline loading. Keep driving past that frame even if PresentMon finishes first. After exiting, check for `Patrick T18 - AMD Profile.rgp` in the ZIP.

Mark glitches as they happen with **Ctrl+Shift** plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Use **5** in the menu to recover surviving logs from an interrupted drive. Treat recovered runs as incomplete. **8** exits.

## What changed

- **Pipeline and cache.** Full startup replay stays enabled. Test 18 prioritizes 295 additional keys associated with long waits and limits speculative retention under memory pressure. Option 1 checks the local cache under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test18\Caches` and skips unnecessary preparation. It can move compatible driver files and the active Test 17 `a75ac62fc014` replay history into an empty replay destination after checking the local game and driver fingerprints. Returning to an earlier test may require rebuilding moved entries. New shader keys, driver changes and previously unseen pipelines can still cost time on first launch.
- **Compute, Mesh and Assets.** Targeted compute shaders reuse eligible reads and simplify lane operations. Mesh preparation can group up to four independent input streams. Raster readers combine compatible adjacent loads. The 5,723 known shader pairs guide local preparation. The menu counts local asset files. The in-game progress bar counts pipelines. Static geometry reuse remains under investigation.
- **Memory and probes.** Upload allocations use finer size classes. Reports track pressure, pipeline retention, grouped mesh work and frames taking at least 100 or 150 ms. Waits can overlap GPU work. The Diagnostic program comparison uses Test 17 GPU timings. Positive deltas mean slower.

## What to send

Send the **T18 Diagnostic and Clean Desktop ZIPs** first, plus any comparison or AMD Profile ZIPs. Include your route, driver version, loading behavior, stutters and visual changes. Review logs for local paths and any raw GPU trace before sharing. Keep game files, saves and generated caches private.
