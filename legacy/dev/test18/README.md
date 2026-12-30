# Patrick 1.0.2 · Test 18

The target is **60 ms average frame time** (about 16.7 FPS) on the manual driving route at native 1920×1080. Use the **Clean** drive to measure performance and **Diagnostic** to investigate where time goes.

## Start in Windows PowerShell

Keep your working Patrick 1.0.1 installation, launcher save and previous test caches. Close Patrick, the game, OBS and AMD Developer Panel. Shader preparation leaves your save alone. Each drive uses a fresh copy, so test progress stays separate.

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

1. Choose **1 · Verify and repair cache** once. Patrick checks the files, reuses compatible entries and prepares missing or changed ones. A complete cache returns straight to the menu. If the download mirror fails, follow the GitHub prompt and leave the requested ZIP unopened. **Preload finished with skips** can include unsupported variants. A second preload is unnecessary after successful verification. If repair fails after the automatic retry, stop and save the error text.
2. Choose **2 · Diagnostic**. Let the game finish loading. At the usual checkpoint press **Ctrl+Shift+1** once and drive the same route for three minutes. Use the same camera and driver as Test 17. **Ctrl+Shift+0** cancels only the manual segment. The automatic eight minutes start at the first game present and can overlap the manual segment. Let both finish.
3. Exit the game normally. **Keep both windows open until the Desktop ZIP is ready**. Choose **3 · Clean** and repeat the same manual drive. Avoid rerunning preparation between comparisons.
4. For additional comparisons, **7** disables only triangle reuse. **6** disables both generated layouts and triangle reuse. Repeat **3** if the differences are small. **4 · AMD Profile** is a separate diagnostic run. It searches for the installed AMD tools and requests a single GPU trace at frame **5,500** to allow more time for pipeline loading. Keep driving past that frame even if PresentMon finishes first. After exiting, check for `Patrick T18 - AMD Profile.rgp` in the ZIP.

Mark glitches as they happen with **Ctrl+Shift** plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Use **5** in the menu to recover surviving logs from an interrupted drive. Treat recovered runs as incomplete. **8** exits.

## What changed

- **Cache repair.** Option 1 checks the current Test 18 cache under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test18\Caches` and automatically looks for matching local files from Test 17 (`a75ac62fc014`) before compiling. It checks compatibility with your game and driver, reuses valid shaders, layouts and pipelines, and regenerates missing, damaged or changed entries. It retries recoverable verification failures once. Cleanup removes old entries only after verifying their replacements. Returning to Test 17 may require rebuilding moved entries.
- **Pipeline replay.** The game still loads pipelines at startup, even after a successful preload. New keys, driver changes and unseen pipelines can add time on first launch. Test 18 prioritizes 295 additional keys associated with long waits and limits speculative retention under memory pressure.
- **Compute, Mesh and Assets.** Targeted compute shaders reuse eligible reads and simplify lane operations. Mesh preparation can group up to four independent input streams. Raster readers combine compatible adjacent loads. The 5,723 known shader pairs guide local preparation. The menu counts local asset files. The in-game progress bar counts pipelines. Static geometry reuse remains under investigation.
- **Memory and probes.** Upload allocations use finer size classes. Reports track pressure, pipeline retention, grouped mesh work and frames taking at least 100 or 150 ms. Waits can overlap GPU work. The Diagnostic program comparison uses Test 17 GPU timings. Positive deltas mean slower.

## What to send

Send the **T18 Diagnostic and Clean Desktop ZIPs** first, plus any comparison or AMD Profile ZIPs. Include your route, driver version, loading behavior, stutters and visual changes. Review logs for local paths and any raw GPU trace before sharing. Keep game files, saves and generated caches private.
